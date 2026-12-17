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

    private var imageProcessingTask: Task<GemmaProcessedImage, Error>?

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

    deinit {
        imageProcessingTask?.cancel()
    }

    /// Downscales and JPEG-encodes raw image bytes off the main actor, cancelling any prior in-flight decode.
    public func attachImage(
        rawData: Data,
        config: GemmaImagePreprocessingConfig = .defaultConfig
    ) async {
        imageProcessingTask?.cancel()
        isProcessingImage = true
        mediaErrorMessage = nil

        let task = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            return try GemmaImagePreprocessor.prepareImageData(rawData, config: config)
        }
        imageProcessingTask = task

        do {
            let processed = try await task.value
            guard !Task.isCancelled else { return }
            attachedImage = processed
            isProcessingImage = false
            imageProcessingTask = nil
        } catch is CancellationError {
            if imageProcessingTask == nil {
                isProcessingImage = false
            }
        } catch {
            mediaErrorMessage = error.localizedDescription
            isProcessingImage = false
            imageProcessingTask = nil
        }
    }

    /// Removes any pending image attachment from the composer and cancels any in-flight decode.
    public func clearAttachedImage() {
        imageProcessingTask?.cancel()
        imageProcessingTask = nil
        isProcessingImage = false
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
        imageProcessingTask?.cancel()
        imageProcessingTask = nil
        isProcessingImage = false
        attachedImage = nil
        attachedAudioClips = []
        mediaErrorMessage = nil
    }

    /// Sends pending media and text to `GemmaPlannerEngine` with a SwiftData-backed task store.
    public func sendTurn(
        text: String,
        modelContext: ModelContext,
        sharedDefaults: OrbitoaSharedDefaults,
        calendar: Calendar = .current,
        referenceDate: Date = Date()
    ) async throws -> GemmaInferenceResponse {
        guard let modelURL = downloadManager.state.modelURL else {
            let expectedPath = (try? ModelStorageLocator.modelFileURL().path) ?? GemmaModelSpec.modelFileName
            throw GemmaPlannerEngineError.modelFileMissing(expectedPath)
        }

        let stagedImage = attachedImage
        let stagedAudio = attachedAudioClips
        let request = GemmaMultimodalRequest(
            text: text,
            images: stagedImage.map { [$0.data] } ?? [],
            audioClips: stagedAudio
        )
        // Release UI-bound references immediately on handoff; restore only if inference fails.
        attachedImage = nil
        attachedAudioClips = []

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
            attachedImage = stagedImage
            attachedAudioClips = stagedAudio
            switch engineError {
            case .modelFileCorrupted, .modelFileMissing:
                downloadManager.invalidateCorruptedModel()
            case .emptyRequest, .runtimeUnavailable, .initializationFailed, .inferenceFailed:
                break
            }
            throw engineError
        } catch {
            attachedImage = stagedImage
            attachedAudioClips = stagedAudio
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