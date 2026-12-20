import Foundation
import Observation
#if canImport(os)
import os
#endif
import SwiftData

private enum GemmaCompanionLog {
    #if canImport(os)
    private static let logger = Logger(subsystem: "com.orbitoa.app", category: "GemmaCompanionService")
    #endif
    static func error(_ message: String) {
        #if canImport(os)
        logger.error("\(message)")
        #endif
    }
}

/// Identifiable processed image attachment ready for composer preview and multimodal inference.
public struct AttachedImageItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let data: Data
    public let thumbnailData: Data
    public let width: Int
    public let height: Int

    public init(
        id: UUID = UUID(),
        data: Data,
        thumbnailData: Data? = nil,
        width: Int = 0,
        height: Int = 0
    ) {
        self.id = id
        self.data = data
        self.thumbnailData = thumbnailData ?? data
        self.width = width
        self.height = height
    }
}

/// Thread-safe handle cancelling any active image preprocessing task upon replacement or deallocation.
private final class ImageProcessingTaskBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<([AttachedImageItem], String?), Never>?

    func replace(with newTask: Task<([AttachedImageItem], String?), Never>?) {
        lock.withLock {
            task?.cancel()
            task = newTask
        }
    }

    /// Drops the stored handle without cancelling it, but only when it still refers to `finished`.
    func clear(ifCurrent finished: Task<([AttachedImageItem], String?), Never>) {
        lock.withLock {
            if task == finished { task = nil }
        }
    }

    deinit {
        lock.withLock {
            task?.cancel()
            task = nil
        }
    }
}

/// Main-actor service coordinating Gemma 4 model downloads, multimodal capture, and tool-enabled inference.
@Observable
@MainActor
public final class GemmaCompanionService {
    public static let maxAttachedImages = 12
    private static let thumbnailConfig = GemmaImagePreprocessingConfig(maxDimension: 180, jpegQuality: 0.72)

    public let downloadManager: ModelDownloadManager
    public let audioRecorder: GemmaAudioRecorder
    public let engine: GemmaPlannerEngine
    public let deviceCapabilities: GemmaDeviceCapabilities

    public private(set) var attachedImages: [AttachedImageItem] = []
    public private(set) var attachedAudioClips: [GemmaAudioClip] = []
    public private(set) var mediaErrorMessage: String?
    public private(set) var isProcessingImage = false

    @ObservationIgnored private let imageProcessingTaskBox = ImageProcessingTaskBox()

    public var isModelReady: Bool {
        downloadManager.state.isReady
    }

    public var ramWarningMessage: String? {
        deviceCapabilities.ramWarningMessage
    }

    public var hasPendingMedia: Bool {
        !attachedImages.isEmpty || !attachedAudioClips.isEmpty
    }

    public var remainingImageCapacity: Int {
        max(0, Self.maxAttachedImages - attachedImages.count)
    }

    public var attachedAudioDurationSeconds: Int {
        let total = attachedAudioClips.map(\.durationSeconds).reduce(0.0, +)
        return Int(total.rounded())
    }

    public init(
        downloadManager: ModelDownloadManager? = nil,
        audioRecorder: GemmaAudioRecorder? = nil,
        engine: GemmaPlannerEngine? = nil,
        deviceCapabilities: GemmaDeviceCapabilities = .current
    ) {
        self.downloadManager = downloadManager ?? .shared
        self.audioRecorder = audioRecorder ?? GemmaAudioRecorder()
        self.deviceCapabilities = deviceCapabilities
        self.engine = engine ?? GemmaPlannerEngine(capabilities: deviceCapabilities)
        self.audioRecorder.onAutoStop = { [weak self] clips in
            self?.handleRecordedAudioClips(clips)
        }
    }

    /// Downscales and JPEG-encodes one raw image off the main actor, appending it up to `maxAttachedImages`.
    public func attachImage(
        rawData: Data,
        config: GemmaImagePreprocessingConfig = .defaultConfig
    ) async {
        await attachImages([rawData], config: config)
    }

    /// Downscales and JPEG-encodes multiple raw images off the main actor, appending up to `maxAttachedImages`.
    public func attachImages(
        _ rawImages: [Data],
        config: GemmaImagePreprocessingConfig = .defaultConfig
    ) async {
        guard !rawImages.isEmpty else { return }
        let availableSlots = remainingImageCapacity
        guard availableSlots > 0 else {
            mediaErrorMessage = "You can attach up to \(Self.maxAttachedImages) photos per message."
            return
        }

        imageProcessingTaskBox.replace(with: nil)
        let batch = Array(rawImages.prefix(availableSlots))
        let thumbConfig = Self.thumbnailConfig
        isProcessingImage = true
        mediaErrorMessage = nil

        let task = Task.detached(priority: .userInitiated) {
            var items: [AttachedImageItem] = []
            items.reserveCapacity(batch.count)
            var firstError: String?
            for rawData in batch {
                if Task.isCancelled { break }
                do {
                    let processed = try GemmaImagePreprocessor.prepareImageData(rawData, config: config)
                    let thumb = try? GemmaImagePreprocessor.prepareImageData(rawData, config: thumbConfig)
                    items.append(
                        AttachedImageItem(
                            data: processed.data,
                            thumbnailData: thumb?.data ?? processed.data,
                            width: processed.width,
                            height: processed.height
                        )
                    )
                } catch {
                    if firstError == nil {
                        firstError = error.localizedDescription
                    }
                }
            }
            return (items, firstError)
        }
        imageProcessingTaskBox.replace(with: task)
        let result = await task.value
        isProcessingImage = false
        imageProcessingTaskBox.clear(ifCurrent: task)

        if !result.0.isEmpty {
            let slotsNow = remainingImageCapacity
            if slotsNow > 0 {
                attachedImages.append(contentsOf: result.0.prefix(slotsNow))
            }
        }
        if let errorMessage = result.1, result.0.isEmpty {
            mediaErrorMessage = errorMessage
        }
    }

    /// Removes a single attached image by its stable identifier.
    public func removeAttachedImage(id: UUID) {
        attachedImages.removeAll { $0.id == id }
    }

    /// Removes all pending image attachments from the composer and cancels any in-flight decode.
    public func clearAttachedImages() {
        imageProcessingTaskBox.replace(with: nil)
        isProcessingImage = false
        attachedImages = []
    }

    /// Starts or stops the chunked audio recorder for short or long voice notes and stores captured WAV chunks.
    public func toggleAudioRecording() async {
        if audioRecorder.isRecording {
            let clips = audioRecorder.stopRecording()
            handleRecordedAudioClips(clips)
            return
        }

        mediaErrorMessage = nil
        let started = await audioRecorder.startRecording()
        guard !started else { return }

        switch audioRecorder.state {
        case .permissionDenied:
            mediaErrorMessage = GemmaAudioRecorderError.permissionDenied.localizedDescription
        case .failed(let message):
            mediaErrorMessage = message
        case .idle, .recording, .finished:
            break
        }
    }

    /// Stops an active recording and returns finalized WAV chunks immediately without leaving stale pills behind.
    public func stopRecordingAndFinalizeAudio() async -> [GemmaAudioClip] {
        guard audioRecorder.isRecording else { return [] }
        let clips = audioRecorder.stopRecording()
        if clips.isEmpty {
            if case .failed(let message) = audioRecorder.state {
                mediaErrorMessage = message
            } else {
                mediaErrorMessage = GemmaAudioRecorderError.emptyRecording.localizedDescription
            }
        } else {
            mediaErrorMessage = nil
        }
        return clips
    }

    /// Cancels any active audio clip recording without attaching partial audio.
    public func cancelActiveRecording() {
        audioRecorder.cancelRecording()
    }

    /// Removes any pending audio clips from the composer.
    public func clearAttachedAudio() {
        attachedAudioClips = []
    }

    /// Dismisses any transient media error banner.
    public func clearMediaError() {
        mediaErrorMessage = nil
    }

    /// Clears all pending media attachments and transient media errors.
    public func clearPendingMedia() {
        imageProcessingTaskBox.replace(with: nil)
        isProcessingImage = false
        attachedImages = []
        attachedAudioClips = []
        mediaErrorMessage = nil
    }

    /// Sends pending (or pre-snapshotted) media and text to `GemmaPlannerEngine`, clearing pills immediately.
    public func sendTurn(
        text: String,
        modelContext: ModelContext,
        sharedDefaults: OrbitoaSharedDefaults,
        calendar: Calendar = .current,
        referenceDate: Date = Date(),
        imagesOverride: [Data]? = nil,
        audioClipsOverride: [GemmaAudioClip]? = nil,
        enableThinking: Bool? = nil,
        mode: GemmaInteractionMode? = nil
    ) async throws -> GemmaInferenceResponse {
        guard let modelURL = downloadManager.state.modelURL else {
            let expectedPath = (try? ModelStorageLocator.modelFileURL().path) ?? GemmaModelSpec.modelFileName
            throw GemmaPlannerEngineError.modelFileMissing(expectedPath)
        }

        let images = imagesOverride ?? attachedImages.map(\.data)
        let audioClips = audioClipsOverride ?? attachedAudioClips
        clearPendingMedia()

        let request = GemmaMultimodalRequest(
            text: text,
            images: images,
            audioClips: audioClips
        )

        let store = SwiftDataGemmaTaskStore(
            modelContext: modelContext,
            sharedDefaults: sharedDefaults,
            calendar: calendar,
            nowProvider: { referenceDate }
        )

        let resolvedMode: GemmaInteractionMode
        if let mode {
            resolvedMode = mode
        } else {
            let shouldThink = enableThinking ?? GemmaThinkingModeDetector.shouldEnableThinking(
                text: text, audioClips: audioClips, userRequestedDeepPlan: false
            )
            resolvedMode = shouldThink ? .strategicPlan : .quickTask
        }
        let shouldThink = resolvedMode.enablesThinking
        do {
            return try await engine.send(
                request, modelURL: modelURL, taskStore: store, mode: resolvedMode
            )
        } catch let engineError as GemmaPlannerEngineError {
            if !store.createdTasks.isEmpty || !store.proposedPlans.isEmpty {
                clearPendingMedia()
                let reply = !store.proposedPlans.isEmpty
                    ? GemmaInferenceResponse.planPreviewConfirmationText(for: store.proposedPlans)
                    : GemmaInferenceResponse.positiveConfirmationText(for: store.createdTasks)
                return GemmaInferenceResponse(
                    replyText: reply,
                    createdTasks: store.createdTasks,
                    proposedPlans: store.proposedPlans,
                    usedThinkingMode: shouldThink
                )
            }
            switch engineError {
            case .modelFileCorrupted, .modelFileMissing:
                downloadManager.invalidateCorruptedModel()
            case .emptyRequest, .runtimeUnavailable, .initializationFailed,
                 .inferenceTimeout, .tokenLimitReached, .emptyResponse,
                 .metalBackendFailed, .memoryPressure, .thermalThrottle,
                 .sessionResetFailed, .inferenceFailed:
                break
            }
            throw engineError
        } catch {
            throw error
        }
    }

    /// Resets the on-device conversation history and clears pending media attachments.
    public func resetConversation() async {
        clearPendingMedia()
        do {
            try await engine.resetConversation()
        } catch GemmaPlannerEngineError.runtimeUnavailable {
            // No active model session loaded yet; clearing pending media is sufficient.
        } catch {
            GemmaCompanionLog.error("Failed resetting on-device conversation: \(error.localizedDescription)")
            mediaErrorMessage = error.localizedDescription
        }
    }

    /// Releases native runtime session handles to reclaim memory.
    public func releaseEngineSession() async {
        await engine.releaseSession()
    }

    private func handleRecordedAudioClips(_ clips: [GemmaAudioClip]) {
        if !clips.isEmpty {
            attachedAudioClips = clips
            mediaErrorMessage = nil
        } else if case .failed(let message) = audioRecorder.state {
            mediaErrorMessage = message
        } else {
            mediaErrorMessage = GemmaAudioRecorderError.emptyRecording.localizedDescription
        }
    }
}
