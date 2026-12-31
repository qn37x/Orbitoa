import Foundation
import Observation
import SwiftData

/// Lifecycle phase of the global hold-to-speak voice action bar.
public enum LiviiQuickVoicePhase: Equatable, Sendable {
    case idle
    case listening
    case thinking
    case preview
    case applied
    case error(String)
}

/// Observable controller driving the global hold-to-speak voice command bar without opening the full chat tab.
@Observable
@MainActor
public final class LiviiQuickVoiceController {
    public private(set) var phase: LiviiQuickVoicePhase = .idle
    public var transcript: String = ""
    public private(set) var replyText: String = ""
    public private(set) var proposedWorkspacePlan: LiviiProposedWorkspacePlan?
    public private(set) var lastInferenceResponse: LiviiInferenceResponse?
    public private(set) var statusBanner: String?
    public private(set) var lastUndoSnapshot: LiviiWorkspaceUndoSnapshot?
    public var language: AICompanionLanguageOption = .english

    private let voiceClient: any TaskVoiceCaptureClient
    private let companionService: LiviiCompanionService
    private let sharedDefaults: LiviiSharedDefaults
    private let calendar: Calendar
    @ObservationIgnored private let listeningTaskBox = LiviiTaskBox<Void, Never>()
    @ObservationIgnored private let activeSpeechTaskBox = LiviiTaskBox<String, Error>()
    @ObservationIgnored private let activeTurnTaskBox = LiviiTaskBox<Void, Never>()
    private var listeningTask: Task<Void, Never>? {
        get { listeningTaskBox.current }
        set { listeningTaskBox.current = newValue }
    }
    private var activeSpeechTask: Task<String, Error>? {
        get { activeSpeechTaskBox.current }
        set { activeSpeechTaskBox.current = newValue }
    }
    private var activeTurnTask: Task<Void, Never>? {
        get { activeTurnTaskBox.current }
        set { activeTurnTaskBox.current = newValue }
    }

    public var canUndo: Bool {
        lastUndoSnapshot != nil
    }

    public var isListening: Bool {
        phase == .listening
    }

    public var isThinking: Bool {
        phase == .thinking
    }

    public init(
        voiceClient: any TaskVoiceCaptureClient = LiveTaskVoiceCaptureClient(),
        companionService: LiviiCompanionService? = nil,
        sharedDefaults: LiviiSharedDefaults = LiviiSharedDefaults(),
        calendar: Calendar = .current
    ) {
        self.voiceClient = voiceClient
        self.companionService = companionService ?? LiviiCompanionService()
        self.sharedDefaults = sharedDefaults
        self.calendar = calendar
    }

    /// Starts live speech capture for a quick workspace voice command.
    public func startListening(localeIdentifier: String? = nil) {
        cancelAllTasks()
        transcript = ""
        replyText = ""
        proposedWorkspacePlan = nil
        lastInferenceResponse = nil
        statusBanner = nil
        phase = .listening
        LiviiHaptics.mediumImpact()

        let resolvedLocale = localeIdentifier ?? language.localeIdentifier
        let client = voiceClient
        listeningTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let authorized = await client.requestAuthorization()
            guard !Task.isCancelled else { return }
            guard authorized else {
                self.phase = .error(TaskVoiceCaptureError.notAuthorized.localizedDescription)
                LiviiHaptics.error()
                return
            }

            let speechTask = Task {
                try await client.streamLiveTranscript(localeIdentifier: resolvedLocale) { partial in
                    Task { @MainActor [weak self] in
                        guard let self, self.phase == .listening else { return }
                        self.transcript = partial
                    }
                }
            }
            self.activeSpeechTask = speechTask
            do {
                let finalText = try await speechTask.value
                guard !Task.isCancelled else { return }
                let cleaned = finalText.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty {
                    self.transcript = cleaned
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                if self.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.phase = .error(error.localizedDescription)
                    LiviiHaptics.error()
                }
            }
        }
    }

    /// Stops live speech capture and returns the trimmed transcript captured so far.
    public func finishListeningAndCaptureTranscript() -> String {
        stopSpeechCaptureOnly()
        return transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Surfaces an empty-transcript error state on the voice bar.
    public func reportEmptyTranscript() {
        phase = .error(TaskVoiceCaptureError.emptyTranscript.localizedDescription)
        LiviiHaptics.error()
    }

    /// Stops listening and routes the captured transcript through `LiviiCompanionService`.
    public func stopAndSubmit(in context: ModelContext, referenceDate: Date = Date()) {
        let trimmed = finishListeningAndCaptureTranscript()
        guard !trimmed.isEmpty else {
            reportEmptyTranscript()
            return
        }
        submitTranscript(trimmed, in: context, referenceDate: referenceDate)
    }

    /// Directly submits a voice command string through the on-device LLM (also used by unit tests).
    public func submitTranscript(
        _ text: String,
        in context: ModelContext,
        referenceDate: Date = Date()
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        transcript = trimmed

        guard companionService.isModelReady else {
            phase = .error("Finish private AI setup in the Livii AI tab to use voice commands.")
            LiviiHaptics.error()
            return
        }

        phase = .thinking
        replyText = ""
        proposedWorkspacePlan = nil
        statusBanner = nil
        LiviiHaptics.lightImpact()

        activeTurnTask?.cancel()
        activeTurnTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let response = try await self.companionService.sendTurn(
                    text: trimmed,
                    modelContext: context,
                    sharedDefaults: self.sharedDefaults,
                    calendar: self.calendar,
                    referenceDate: referenceDate,
                    mode: .quickTask
                )
                guard !Task.isCancelled else { return }
                self.lastInferenceResponse = response
                self.replyText = response.replyText
                self.proposedWorkspacePlan = response.proposedWorkspacePlans.last
                self.phase = .preview
                LiviiHaptics.success()
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                self.phase = .error(error.localizedDescription)
                LiviiHaptics.error()
            }
        }
    }

    /// Toggles selection of a single proposed operation inside the compact preview card.
    public func toggleOperation(id: UUID) {
        guard var plan = proposedWorkspacePlan, !plan.isApplied,
              let idx = plan.operations.firstIndex(where: { $0.id == id }) else { return }
        plan.operations[idx].isSelected.toggle()
        proposedWorkspacePlan = plan
        LiviiHaptics.selection()
    }

    /// Atomically applies all selected operations in the current voice-proposed workspace plan.
    @discardableResult
    public func applyProposedPlan(in context: ModelContext) -> Int {
        guard var plan = proposedWorkspacePlan, !plan.isApplied else { return 0 }
        let result = LiviiWorkspaceChangeApplier.apply(
            plan, in: context, sharedDefaults: sharedDefaults, calendar: calendar
        )
        guard result.appliedCount > 0 else {
            statusBanner = result.statusText
            return 0
        }
        plan.isApplied = true
        proposedWorkspacePlan = plan
        lastUndoSnapshot = result.undoSnapshot
        statusBanner = result.statusText
        phase = .applied
        LiviiHaptics.success()
        return result.appliedCount
    }

    /// Reverts the last applied change plan from the quick voice bar.
    @discardableResult
    public func undoLastAppliedPlan(in context: ModelContext) -> Bool {
        guard let snapshot = lastUndoSnapshot else { return false }
        let restored = LiviiWorkspaceChangeApplier.undo(
            snapshot, in: context, sharedDefaults: sharedDefaults, calendar: calendar
        )
        if var plan = proposedWorkspacePlan {
            plan.isApplied = false
            proposedWorkspacePlan = plan
            phase = .preview
        }
        lastUndoSnapshot = nil
        statusBanner = restored ? "Changes undone" : "Couldn't undo changes"
        LiviiHaptics.lightImpact()
        return restored
    }

    /// Cancels any active voice capture or inference and resets the controller to `.idle`.
    public func dismiss() {
        cancelAllTasks()
        phase = .idle
        transcript = ""
        replyText = ""
        proposedWorkspacePlan = nil
        lastInferenceResponse = nil
        statusBanner = nil
        lastUndoSnapshot = nil
    }

    private func stopSpeechCaptureOnly() {
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        listeningTask?.cancel()
        listeningTask = nil
    }

    private func cancelAllTasks() {
        stopSpeechCaptureOnly()
        activeTurnTask?.cancel()
        activeTurnTask = nil
    }
}
