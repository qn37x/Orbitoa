#if canImport(AVFoundation)
import AVFoundation
#endif
import Foundation
#if canImport(Speech)
import Speech
#endif

/// Lifecycle state for voice-driven task capture in the composer.
public enum TaskVoiceCaptureState: Equatable, Sendable {
    case idle
    case listening
    case finished(String)
    case denied
    case failed(String)
}

/// Typed failures emitted by `TaskVoiceCaptureClient` implementations.
public enum TaskVoiceCaptureError: Error, LocalizedError, Equatable, Sendable {
    case notAuthorized
    case recognizerUnavailable
    case emptyTranscript
    case captureFailed(String)

    public var errorDescription: String? {
        switch self {
        case .notAuthorized:
            return "Microphone or speech recognition permission is disabled."
        case .recognizerUnavailable:
            return "Speech recognition is currently unavailable on this device."
        case .emptyTranscript:
            return "No speech was detected. Try speaking again or type your task."
        case .captureFailed(let message):
            return message
        }
    }
}

/// Injectable speech capture client used to request permission and transcribe spoken tasks.
public protocol TaskVoiceCaptureClient: Sendable {
    func requestAuthorization() async -> Bool
    func captureSampleTranscript() async throws -> String
    func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String
}

public extension TaskVoiceCaptureClient {
    func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        let transcript = try await captureSampleTranscript()
        onPartialTranscript(transcript)
        return transcript
    }
}

/// Deterministic mock voice capture client for previews and unit tests.
public struct MockTaskVoiceCaptureClient: TaskVoiceCaptureClient, Equatable, Sendable {
    public let isAuthorized: Bool
    public let sampleTranscript: String
    public let partialTranscripts: [String]
    public let failureMessage: String?

    public init(
        isAuthorized: Bool = true,
        sampleTranscript: String = "Do laundry for 45 minutes in the evening",
        partialTranscripts: [String] = [],
        failureMessage: String? = nil
    ) {
        self.isAuthorized = isAuthorized
        self.sampleTranscript = sampleTranscript
        self.partialTranscripts = partialTranscripts
        self.failureMessage = failureMessage
    }

    public func requestAuthorization() async -> Bool {
        isAuthorized
    }

    public func captureSampleTranscript() async throws -> String {
        guard isAuthorized else {
            throw TaskVoiceCaptureError.notAuthorized
        }
        if let failureMessage {
            throw TaskVoiceCaptureError.captureFailed(failureMessage)
        }
        return sampleTranscript
    }

    public func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        guard isAuthorized else {
            throw TaskVoiceCaptureError.notAuthorized
        }
        if let failureMessage {
            throw TaskVoiceCaptureError.captureFailed(failureMessage)
        }
        for partial in partialTranscripts {
            try Task.checkCancellation()
            onPartialTranscript(partial)
        }
        onPartialTranscript(sampleTranscript)
        return sampleTranscript
    }
}

/// Live Speech and AVFoundation voice capture client for iOS devices.
public struct LiveTaskVoiceCaptureClient: TaskVoiceCaptureClient, Sendable {
    public init() {}

    public func requestAuthorization() async -> Bool {
        #if canImport(Speech) && canImport(AVFoundation)
        let speechAuthorized = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
        guard speechAuthorized else { return false }
        return await AVAudioApplication.requestRecordPermission()
        #else
        return false
        #endif
    }

    public func captureSampleTranscript() async throws -> String {
        #if canImport(Speech) && canImport(AVFoundation)
        let recognizer = try resolveAuthorizedRecognizer(localeIdentifier: nil)
        let session = LiveSpeechCaptureSession(
            recognizer: recognizer,
            timeoutSeconds: 5.0,
            onPartialTranscript: nil
        )
        return try await session.capture()
        #else
        throw TaskVoiceCaptureError.recognizerUnavailable
        #endif
    }

    public func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        #if canImport(Speech) && canImport(AVFoundation)
        #if compiler(>=6.2)
        if #available(iOS 26.0, *),
           let transcript = try await TaskSpeechAnalyzerSession.tryCapture(
               localeIdentifier: localeIdentifier,
               timeoutSeconds: 58.0,
               onPartialTranscript: onPartialTranscript
           ) {
            return transcript
        }
        #endif
        let recognizer = try resolveAuthorizedRecognizer(localeIdentifier: localeIdentifier)
        let session = LiveSpeechCaptureSession(
            recognizer: recognizer,
            timeoutSeconds: 58.0,
            onPartialTranscript: onPartialTranscript
        )
        return try await session.capture()
        #else
        throw TaskVoiceCaptureError.recognizerUnavailable
        #endif
    }

    #if canImport(Speech) && canImport(AVFoundation)
    private func resolveAuthorizedRecognizer(localeIdentifier: String?) throws -> SFSpeechRecognizer {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized,
              AVAudioApplication.shared.recordPermission == .granted else {
            throw TaskVoiceCaptureError.notAuthorized
        }
        let candidateIDs = [localeIdentifier, "es-MX", "en-US"].compactMap { $0 }
        for candidate in candidateIDs {
            if let localized = SFSpeechRecognizer(locale: Locale(identifier: candidate)),
               localized.isAvailable {
                return localized
            }
        }
        guard let fallback = SFSpeechRecognizer(), fallback.isAvailable else {
            throw TaskVoiceCaptureError.recognizerUnavailable
        }
        return fallback
    }
    #endif
}


/// Accumulates live speech segments across on-device iOS `SFSpeechRecognizer` pause resets
/// so pausing mid-dictation never erases previously spoken text.
public struct LiveTranscriptAccumulator: Sendable, Equatable {
    public private(set) var committedText = ""
    public private(set) var currentSegmentText = ""

    public init() {}

    public var combinedText: String {
        let parts = [committedText, currentSegmentText]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parts.joined(separator: " ")
    }

    /// Ingests the latest `formattedString` from `SFSpeechRecognizer`, preserving prior segments across pauses.
    @discardableResult
    public mutating func ingest(_ rawTranscript: String) -> String {
        let incoming = rawTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !incoming.isEmpty else {
            commitCurrentSegmentIfNeeded()
            return combinedText
        }

        if !currentSegmentText.isEmpty, Self.didSegmentReset(previous: currentSegmentText, incoming: incoming) {
            commitCurrentSegmentIfNeeded()
        }
        currentSegmentText = incoming
        return combinedText
    }

    public mutating func commitCurrentSegmentIfNeeded() {
        let trimmed = currentSegmentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if committedText.isEmpty {
            committedText = trimmed
        } else {
            committedText = "\(committedText) \(trimmed)"
        }
        currentSegmentText = ""
    }

    private static func didSegmentReset(previous: String, incoming: String) -> Bool {
        let prevLower = previous.lowercased()
        let nextLower = incoming.lowercased()
        if nextLower.hasPrefix(prevLower) || prevLower.hasPrefix(nextLower) {
            // If incoming shrank drastically (e.g. >50% shorter) and isn't a brief typo correction, treat as reset.
            return incoming.count * 2 < previous.count && previous.count >= 16
        }

        let prevWords = normalizedWords(prevLower)
        let nextWords = normalizedWords(nextLower)
        guard prevWords.count >= 2, let firstPrev = prevWords.first, let firstNext = nextWords.first else {
            return false
        }
        let sharesStart = firstPrev == firstNext
            || firstPrev.prefix(3) == firstNext.prefix(3)
        if sharesStart { return false }

        let overlap = Set(prevWords).intersection(Set(nextWords)).count
        let overlapRatio = Double(overlap) / Double(max(1, min(prevWords.count, nextWords.count)))
        return overlapRatio < 0.35
    }

    private static func normalizedWords(_ text: String) -> [String] {
        text.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
    }
}

#if canImport(Speech) && canImport(AVFoundation)
private final class LiveSpeechCaptureSession: @unchecked Sendable {
    private let recognizer: SFSpeechRecognizer
    private let timeoutSeconds: TimeInterval
    private let onPartialTranscript: (@Sendable (String) -> Void)?
    private let audioEngine = AVAudioEngine()
    private let lock = NSLock()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private var timeoutWorkItem: DispatchWorkItem?
    private var transcriptAccumulator = LiveTranscriptAccumulator()
    private var hasCompleted = false
    private var continuation: CheckedContinuation<String, Error>?

    init(
        recognizer: SFSpeechRecognizer,
        timeoutSeconds: TimeInterval,
        onPartialTranscript: (@Sendable (String) -> Void)?
    ) {
        self.recognizer = recognizer
        self.timeoutSeconds = timeoutSeconds
        self.onPartialTranscript = onPartialTranscript
    }

    func capture() async throws -> String {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                lock.lock()
                if Task.isCancelled || hasCompleted {
                    hasCompleted = true
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                self.continuation = continuation
                lock.unlock()

                do {
                    try startAudioCapture()
                } catch is CancellationError {
                    finish(with: .failure(CancellationError()))
                } catch let captureError as TaskVoiceCaptureError {
                    finish(with: .failure(captureError))
                } catch {
                    finish(with: .failure(TaskVoiceCaptureError.captureFailed(error.localizedDescription)))
                }
            }
        } onCancel: {
            finish(with: .failure(CancellationError()))
        }
    }

    private func startAudioCapture() throws {
        if isCancelledOrCompleted() {
            throw CancellationError()
        }

        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            cleanupAudioResources(inputNode: nil, request: nil, audioSession: audioSession)
            throw TaskVoiceCaptureError.captureFailed("Audio input is currently unavailable.")
        }

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        if recognizer.supportsOnDeviceRecognition {
            request.requiresOnDeviceRecognition = true
        }

        lock.lock()
        if hasCompleted || Task.isCancelled {
            lock.unlock()
            cleanupAudioResources(inputNode: nil, request: request, audioSession: audioSession)
            throw CancellationError()
        }
        recognitionRequest = request
        lock.unlock()

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }

        audioEngine.prepare()
        if isCancelledOrCompleted() {
            cleanupAudioResources(inputNode: inputNode, request: request, audioSession: audioSession)
            throw CancellationError()
        }

        do {
            try audioEngine.start()
        } catch {
            cleanupAudioResources(inputNode: inputNode, request: request, audioSession: audioSession)
            throw error
        }

        if isCancelledOrCompleted() {
            cleanupAudioResources(inputNode: inputNode, request: request, audioSession: audioSession)
            throw CancellationError()
        }

        try startRecognitionTask(with: request, inputNode: inputNode, audioSession: audioSession)
    }

    private func startRecognitionTask(
        with request: SFSpeechAudioBufferRecognitionRequest,
        inputNode: AVAudioInputNode,
        audioSession: AVAudioSession
    ) throws {
        let task = recognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self else { return }
            if let result {
                let text = result.bestTranscription.formattedString
                self.lock.lock()
                let combined = self.transcriptAccumulator.ingest(text)
                let partialHandler = self.onPartialTranscript
                let completed = self.hasCompleted
                self.lock.unlock()
                if !completed, !combined.isEmpty {
                    partialHandler?(combined)
                }
                if result.isFinal {
                    self.completeWithLatestTranscript()
                    return
                }
            }
            if let error {
                self.finish(with: .failure(TaskVoiceCaptureError.captureFailed(error.localizedDescription)))
            }
        }

        lock.lock()
        if hasCompleted || Task.isCancelled {
            lock.unlock()
            task.cancel()
            cleanupAudioResources(inputNode: inputNode, request: request, audioSession: audioSession)
            throw CancellationError()
        }
        let workItem = DispatchWorkItem { [weak self] in
            self?.completeWithLatestTranscript()
        }
        recognitionTask = task
        timeoutWorkItem = workItem
        lock.unlock()

        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + timeoutSeconds,
            execute: workItem
        )
    }

    private func completeWithLatestTranscript() {
        lock.lock()
        transcriptAccumulator.commitCurrentSegmentIfNeeded()
        let text = transcriptAccumulator.combinedText.trimmingCharacters(in: .whitespacesAndNewlines)
        lock.unlock()
        if text.isEmpty {
            finish(with: .failure(TaskVoiceCaptureError.emptyTranscript))
        } else {
            finish(with: .success(text))
        }
    }

    private func finish(with result: Result<String, Error>) {
        lock.lock()
        guard !hasCompleted else {
            lock.unlock()
            return
        }
        hasCompleted = true
        let activeContinuation = continuation
        continuation = nil
        let activeRequest = recognitionRequest
        recognitionRequest = nil
        let activeTask = recognitionTask
        recognitionTask = nil
        let activeTimeout = timeoutWorkItem
        timeoutWorkItem = nil
        lock.unlock()

        activeTimeout?.cancel()
        cleanupAudioResources(
            inputNode: audioEngine.inputNode,
            request: activeRequest,
            audioSession: AVAudioSession.sharedInstance()
        )
        activeTask?.cancel()

        activeContinuation?.resume(with: result)
    }

    private func isCancelledOrCompleted() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return hasCompleted || Task.isCancelled
    }

    private func cleanupAudioResources(
        inputNode: AVAudioInputNode?,
        request: SFSpeechAudioBufferRecognitionRequest?,
        audioSession: AVAudioSession
    ) {
        audioEngine.stop()
        inputNode?.removeTap(onBus: 0)
        request?.endAudio()
        try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
#endif
