import Foundation
import Observation
import SwiftData

/// Main-actor service coordinating Gemma 4 model downloads, multimodal capture, and tool-enabled inference.
@Observable
@MainActor
public final class GemmaCompanionService {
    public let downloadManager: ModelDownloadManager
    public let audioRecorder: GemmaAudioRecorder
    public let engine: GemmaPlannerEngine
    public let deviceCapabilities: GemmaDeviceCapabilities

    public private(set) var attachedImage: GemmaProcessedImage?
    public private(set) var attachedAudioClips: [GemmaAudioClip] = []
    public private(set) var mediaErrorMessage: String?
    public private(set) var isProcessingImage = false

    public var isModelReady: Bool {
        downloadManager.state.isReady
    }

    public var ramWarningMessage: String? {
        deviceCapabilities.ramWarningMessage
    }

    public var hasPendingMedia: Bool {
        attachedImage != nil || !attachedAudioClips.isEmpty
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

    /// Downscales and JPEG-encodes raw image bytes off the main actor, storing the processed image.
    public func attachImage(
        rawData: Data,
        config: GemmaImagePreprocessingConfig = .defaultConfig
    ) async {
        isProcessingImage = true
        mediaErrorMessage = nil
        defer { isProcessingImage = false }

        do {
            let processed = try await Task.detached(priority: .userInitiated) {
                try GemmaImagePreprocessor.prepareImageData(rawData, config: config)
            }.value
            attachedImage = processed
        } catch {
            mediaErrorMessage = error.localizedDescription
        }
    }

    /// Removes any pending image attachment from the composer.
    public func clearAttachedImage() {
        attachedImage = nil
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

    /// Cancels any active audio clip recording without attaching partial audio.
    public func cancelActiveRecording() {
        audioRecorder.cancelRecording()
    }

    /// Removes any pending audio clips from the composer.
    public func clearAttachedAudio() {
        attachedAudioClips = []
    }

    /// Clears all pending media attachments and transient media errors.
    public func clearPendingMedia() {
        attachedImage = nil
        attachedAudioClips = []
        mediaErrorMessage = nil
    }

    /// Sends pending media and text to `GemmaPlannerEngine` with a SwiftData-backed task store.
    public func sendTurn(
        text: String,
        modelContext: ModelContext,
        sharedDefaults: YolloaSharedDefaults,
        calendar: Calendar = .current,
        referenceDate: Date = Date()
    ) async throws -> GemmaInferenceResponse {
        guard let modelURL = downloadManager.state.modelURL else {
            let expectedPath = (try? ModelStorageLocator.modelFileURL().path) ?? GemmaModelSpec.modelFileName
            throw GemmaPlannerEngineError.modelFileMissing(expectedPath)
        }

        let images = attachedImage.map { [$0.data] } ?? []
        let audioClips = attachedAudioClips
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

        do {
            let response = try await engine.send(request, modelURL: modelURL, taskStore: store)
            clearPendingMedia()
            return response
        } catch let engineError as GemmaPlannerEngineError {
            if !store.createdTasks.isEmpty {
                clearPendingMedia()
                return GemmaInferenceResponse(
                    replyText: GemmaInferenceResponse.positiveConfirmationText(for: store.createdTasks),
                    createdTasks: store.createdTasks
                )
            }
            switch engineError {
            case .modelFileCorrupted, .modelFileMissing:
                downloadManager.invalidateCorruptedModel()
            case .emptyRequest, .runtimeUnavailable, .initializationFailed, .inferenceFailed:
                break
            }
            throw engineError
        }
    }

    /// Resets the on-device conversation history and clears pending media attachments.
    public func resetConversation() async {
        try? await engine.resetConversation()
        clearPendingMedia()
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
