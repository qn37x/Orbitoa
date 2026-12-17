#if canImport(AVFoundation)
import AVFoundation
#endif
import Foundation
import Observation
#if canImport(os)
import os
#endif

private enum AudioRecorderLog {
    #if canImport(os)
    private static let logger = Logger(subsystem: "com.orbitoa.app", category: "GemmaAudioRecorder")
    #endif
    static func error(_ message: String) {
        #if canImport(os)
        logger.error("\(message)")
        #endif
    }
}

/// Observable lifecycle state of `GemmaAudioRecorder`.
public enum GemmaAudioRecordingState: Equatable, Sendable {
    case idle, permissionDenied
    case recording(elapsedSeconds: Int, remainingSeconds: Int)
    case finished([GemmaAudioClip])
    case failed(String)
}

/// Typed errors produced by `GemmaAudioRecordingSession` and `GemmaAudioRecorder`.
public enum GemmaAudioRecorderError: Error, LocalizedError, Equatable, Sendable {
    case permissionDenied, sessionUnavailable, recordingNotStarted, emptyRecording, recordingFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied: "Microphone permission is required to record audio."
        case .sessionUnavailable: "Audio recording session is unavailable on this device."
        case .recordingNotStarted: "No active audio recording session was started."
        case .emptyRecording: "No audio samples were captured during the recording."
        case .recordingFailed: "Orbitoa couldn't record your voice note. Please try again."
        }
    }
}

/// Thread-safe abstraction over platform microphone recording.
public protocol GemmaAudioRecordingSession: Sendable {
    func requestMicrophonePermission() async -> Bool
    func startRecording(to fileURL: URL) throws
    func stopRecording() throws -> Data
    func stopRecordingToClips(chunkDurationSeconds: Int, overlapSeconds: Double) throws -> [GemmaAudioClip]
    func cancelRecording()
}

public extension GemmaAudioRecordingSession {
    func stopRecordingToClips(chunkDurationSeconds: Int, overlapSeconds: Double) throws -> [GemmaAudioClip] {
        GemmaAudioWAVProcessor.chunkWAVData(
            try stopRecording(), maxDurationSeconds: chunkDurationSeconds, overlapSeconds: overlapSeconds
        )
    }
}

/// Live `AVAudioRecorder`-backed session capturing 16 kHz mono 16-bit PCM WAV audio.
public final class LiveAVAudioRecordingSession: GemmaAudioRecordingSession, @unchecked Sendable {
    private let lock = NSLock()
    #if canImport(AVFoundation)
    private var recorder: AVAudioRecorder?
    #endif
    private var activeFileURL: URL?

    public init() {}

    public func requestMicrophonePermission() async -> Bool {
        #if canImport(AVFoundation)
        return await AVAudioApplication.requestRecordPermission()
        #else
        return false
        #endif
    }

    public func startRecording(to fileURL: URL) throws {
        #if canImport(AVFoundation)
        try lock.withLock {
            cleanUpLockedRecorder()
            let audioSession = AVAudioSession.sharedInstance()
            do {
                try audioSession.setCategory(.record, mode: .measurement)
                try audioSession.setActive(true)
                let newRecorder = try AVAudioRecorder(url: fileURL, settings: GemmaAudioFormatSpec.recorderSettings)
                guard newRecorder.prepareToRecord(), newRecorder.record() else {
                    throw GemmaAudioRecorderError.recordingFailed("Unable to start AVAudioRecorder.")
                }
                recorder = newRecorder
                activeFileURL = fileURL
            } catch {
                AudioRecorderLog.error("Failed starting audio recording: \(error.localizedDescription)")
                try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
                try? FileManager.default.removeItem(at: fileURL)
                if let recorderError = error as? GemmaAudioRecorderError { throw recorderError }
                throw GemmaAudioRecorderError.recordingFailed(error.localizedDescription)
            }
        }
        #else
        throw GemmaAudioRecorderError.sessionUnavailable
        #endif
    }

    public func stopRecording() throws -> Data {
        #if canImport(AVFoundation)
        return try lock.withLock {
            let fileURL = try stopLockedRecorderAndReturnURL()
            defer { try? FileManager.default.removeItem(at: fileURL) }
            let data: Data
            do { data = try Data(contentsOf: fileURL) } catch {
                AudioRecorderLog.error("Failed reading recorded WAV file: \(error.localizedDescription)")
                throw GemmaAudioRecorderError.recordingFailed(error.localizedDescription)
            }
            guard !data.isEmpty else { throw GemmaAudioRecorderError.emptyRecording }
            return data
        }
        #else
        throw GemmaAudioRecorderError.recordingNotStarted
        #endif
    }

    public func stopRecordingToClips(chunkDurationSeconds: Int, overlapSeconds: Double) throws -> [GemmaAudioClip] {
        #if canImport(AVFoundation)
        return try lock.withLock {
            let fileURL = try stopLockedRecorderAndReturnURL()
            defer { try? FileManager.default.removeItem(at: fileURL) }
            do {
                let clips = try GemmaAudioWAVProcessor.chunkAudioFile(
                    at: fileURL, chunkDurationSeconds: chunkDurationSeconds, overlapSeconds: overlapSeconds
                )
                guard !clips.isEmpty else { throw GemmaAudioRecorderError.emptyRecording }
                return clips
            } catch let recorderError as GemmaAudioRecorderError {
                throw recorderError
            } catch {
                AudioRecorderLog.error("Failed chunking recorded audio file: \(error.localizedDescription)")
                throw GemmaAudioRecorderError.recordingFailed(error.localizedDescription)
            }
        }
        #else
        throw GemmaAudioRecorderError.recordingNotStarted
        #endif
    }

    public func cancelRecording() {
        #if canImport(AVFoundation)
        lock.withLock { cleanUpLockedRecorder() }
        #endif
    }

    #if canImport(AVFoundation)
    private func stopLockedRecorderAndReturnURL() throws -> URL {
        guard let activeRecorder = recorder, let fileURL = activeFileURL else {
            throw GemmaAudioRecorderError.recordingNotStarted
        }
        recorder = nil; activeFileURL = nil; activeRecorder.stop()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        return fileURL
    }

    private func cleanUpLockedRecorder() {
        let hadActiveSession = recorder != nil || activeFileURL != nil
        recorder?.stop(); recorder = nil
        if let fileURL = activeFileURL { try? FileManager.default.removeItem(at: fileURL) }
        activeFileURL = nil
        if hadActiveSession { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
    }
    #endif
}

/// Main-actor coordinator managing bounded WAV audio capture and automatic chunking.
@Observable
@MainActor
public final class GemmaAudioRecorder {
    public private(set) var state: GemmaAudioRecordingState = .idle
    public private(set) var elapsedSeconds: Int = 0
    public let maxDurationSeconds: Int; public let chunkDurationSeconds: Int; public let chunkOverlapSeconds: Double
    public var onAutoStop: (([GemmaAudioClip]) -> Void)?
    public var remainingSeconds: Int { max(0, maxDurationSeconds - elapsedSeconds) }
    public var isRecording: Bool { if case .recording = state { return true }; return false }

    private let session: any GemmaAudioRecordingSession
    private let tickIntervalNanoseconds: UInt64
    private var countdownTask: Task<Void, Never>?
    private var isStartingRecording = false

    public init(
        session: any GemmaAudioRecordingSession = LiveAVAudioRecordingSession(),
        maxDurationSeconds: Int = GemmaAudioFormatSpec.maxRecordingDurationSeconds,
        chunkDurationSeconds: Int = GemmaAudioFormatSpec.chunkDurationSeconds,
        chunkOverlapSeconds: Double = GemmaAudioFormatSpec.defaultChunkOverlapSeconds,
        tickIntervalNanoseconds: UInt64 = 1_000_000_000
    ) {
        self.session = session
        self.maxDurationSeconds = max(1, maxDurationSeconds)
        self.chunkDurationSeconds = max(1, chunkDurationSeconds)
        self.chunkOverlapSeconds = chunkOverlapSeconds.isFinite && chunkOverlapSeconds >= 0 ? chunkOverlapSeconds : 0.0
        self.tickIntervalNanoseconds = max(1, tickIntervalNanoseconds)
    }

    deinit { session.cancelRecording() }

    /// Formats an elapsed or remaining second count as `m:ss` (for example, `0:05` or `10:00`).
    public static func formattedDuration(_ seconds: Int) -> String {
        let clamped = max(0, seconds)
        let remainder = clamped % 60
        return "\(clamped / 60):\(remainder < 10 ? "0" : "")\(remainder)"
    }

    /// Requests microphone access, starts capturing WAV audio, and begins the countdown timer.
    public func startRecording() async -> Bool {
        guard !isRecording, !isStartingRecording else { return false }
        isStartingRecording = true
        defer { isStartingRecording = false }
        let granted = await session.requestMicrophonePermission()
        guard isStartingRecording, !isRecording, !Task.isCancelled else { return false }
        guard granted else { elapsedSeconds = 0; state = .permissionDenied; return false }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("gemma_recording_\(UUID().uuidString)").appendingPathExtension("wav")
        do { try session.startRecording(to: fileURL) } catch {
            AudioRecorderLog.error("Audio recording start failed: \(Self.rawErrorDetails(for: error))")
            elapsedSeconds = 0; state = .failed(Self.userFacingErrorMessage(for: error))
            return false
        }
        elapsedSeconds = 0; state = .recording(elapsedSeconds: 0, remainingSeconds: maxDurationSeconds)
        startCountdownTask()
        return true
    }

    /// Stops an active recording, chunks the resulting WAV payload, and updates `state`.
    @discardableResult
    public func stopRecording() -> [GemmaAudioClip] {
        countdownTask?.cancel()
        countdownTask = nil
        guard isRecording else { return [] }
        let effectiveChunkSeconds = min(maxDurationSeconds, chunkDurationSeconds)
        let effectiveOverlap = maxDurationSeconds > chunkDurationSeconds ? chunkOverlapSeconds : 0.0
        do {
            let clips = try session.stopRecordingToClips(
                chunkDurationSeconds: effectiveChunkSeconds, overlapSeconds: effectiveOverlap
            )
            state = clips.isEmpty ? .failed(GemmaAudioRecorderError.emptyRecording.localizedDescription) : .finished(clips)
            return clips
        } catch {
            AudioRecorderLog.error("Audio recording stop failed: \(Self.rawErrorDetails(for: error))")
            state = .failed(Self.userFacingErrorMessage(for: error))
            return []
        }
    }

    /// Cancels an active recording and resets state back to `.idle`.
    public func cancelRecording() {
        isStartingRecording = false
        countdownTask?.cancel()
        countdownTask = nil
        session.cancelRecording()
        elapsedSeconds = 0
        state = .idle
    }

    private func startCountdownTask() {
        countdownTask?.cancel()
        let interval = tickIntervalNanoseconds
        let limit = maxDurationSeconds
        countdownTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: interval)
                guard !Task.isCancelled, let self, self.isRecording else { return }
                let nextElapsed = min(limit, self.elapsedSeconds + 1)
                self.elapsedSeconds = nextElapsed
                if nextElapsed >= limit {
                    let clips = self.stopRecording()
                    self.onAutoStop?(clips)
                    return
                }
                self.state = .recording(elapsedSeconds: nextElapsed, remainingSeconds: max(0, limit - nextElapsed))
            }
        }
    }

    private static func rawErrorDetails(for error: Error) -> String {
        if case .recordingFailed(let detail) = error as? GemmaAudioRecorderError { return detail }
        return error.localizedDescription
    }

    private static func userFacingErrorMessage(for error: Error) -> String {
        if let recorderError = error as? GemmaAudioRecorderError { return recorderError.localizedDescription }
        return GemmaAudioRecorderError.recordingFailed(error.localizedDescription).localizedDescription
    }
}
