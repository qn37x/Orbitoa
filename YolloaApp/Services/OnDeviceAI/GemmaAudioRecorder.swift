#if canImport(AVFoundation)
import AVFoundation
#endif
import Foundation
import Observation

/// Audio capture and chunking specification for Gemma on-device multimodal inference.
public enum GemmaAudioFormatSpec: Sendable {
    public static let sampleRate: Double = 16_000
    public static let channelCount: Int = 1
    public static let bitDepth: Int = 16
    public static let bytesPerSample: Int = 2
    public static let bytesPerSecond: Int = 32_000
    public static let maxClipDurationSeconds: Int = 30
    public static let maxChunkPayloadBytes: Int = 960_000

    public static var recorderSettings: [String: Any] {
        #if canImport(AVFoundation)
        [
            AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: channelCount, AVLinearPCMBitDepthKey: bitDepth,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsFloatKey: false
        ]
        #else
        [:]
        #endif
    }
}

/// A standalone WAV audio chunk produced by recording or splitting a longer clip.
public struct GemmaAudioClip: Equatable, Sendable {
    public let wavData: Data
    public let durationSeconds: Double
    public let sampleRate: Int
    public let channelCount: Int
    public let chunkIndex: Int
    public let totalChunks: Int

    public init(
        wavData: Data, durationSeconds: Double, sampleRate: Int,
        channelCount: Int, chunkIndex: Int, totalChunks: Int
    ) {
        self.wavData = wavData
        self.durationSeconds = durationSeconds
        self.sampleRate = sampleRate
        self.channelCount = channelCount
        self.chunkIndex = chunkIndex
        self.totalChunks = totalChunks
    }
}

/// Parsed metadata and raw PCM payload extracted from a RIFF/WAVE container.
public struct GemmaWAVInfo: Equatable, Sendable {
    public let sampleRate: Int
    public let channelCount: Int
    public let bitDepth: Int
    public let pcmData: Data

    public init(sampleRate: Int, channelCount: Int, bitDepth: Int, pcmData: Data) {
        self.sampleRate = sampleRate
        self.channelCount = channelCount
        self.bitDepth = bitDepth
        self.pcmData = pcmData
    }
}

/// Pure RIFF/WAVE encoder, parser, duration calculator, and frame-aligned chunker.
public enum GemmaAudioWAVProcessor: Sendable {
    private static let riffSignature: [UInt8] = [0x52, 0x49, 0x46, 0x46]
    private static let waveSignature: [UInt8] = [0x57, 0x41, 0x56, 0x45]
    private static let fmtChunkID: [UInt8] = [0x66, 0x6D, 0x74, 0x20]
    private static let dataChunkID: [UInt8] = [0x64, 0x61, 0x74, 0x61]

    /// Wraps raw linear PCM bytes in a standard 44-byte little-endian RIFF/WAVE header.
    public static func makeWAVData(
        fromPCM16Data pcmData: Data, sampleRate: Int = 16_000, channelCount: Int = 1, bitDepth: Int = 16
    ) -> Data {
        let safeRate = min(max(1, sampleRate), Int(UInt32.max))
        let safeChannels = min(max(1, channelCount), Int(UInt16.max))
        let safeBitDepth = min(max(8, (bitDepth / 8) * 8), Int(UInt16.max))
        let frameMul = safeChannels.multipliedReportingOverflow(by: safeBitDepth / 8)
        let bytesPerFrame = frameMul.overflow ? Int(UInt16.max) : min(frameMul.partialValue, Int(UInt16.max))
        let rateMul = safeRate.multipliedReportingOverflow(by: bytesPerFrame)
        let byteRate = rateMul.overflow ? Int(UInt32.max) : min(rateMul.partialValue, Int(UInt32.max))
        let dataSize = UInt32(min(Int(UInt32.max), max(0, pcmData.count)))
        let riffSize = UInt32(min(Int(UInt32.max) - 36, max(0, pcmData.count)) + 36)

        var header = Data()
        header.reserveCapacity(44 + pcmData.count)
        header.append(contentsOf: riffSignature)
        appendLE(riffSize, to: &header)
        header.append(contentsOf: waveSignature)
        header.append(contentsOf: fmtChunkID)
        appendLE(UInt32(16), to: &header)
        appendLE(UInt16(1), to: &header)
        appendLE(UInt16(safeChannels), to: &header)
        appendLE(UInt32(safeRate), to: &header)
        appendLE(UInt32(byteRate), to: &header)
        appendLE(UInt16(bytesPerFrame), to: &header)
        appendLE(UInt16(safeBitDepth), to: &header)
        header.append(contentsOf: dataChunkID)
        appendLE(dataSize, to: &header)
        header.append(pcmData)
        return header
    }

    /// Parses a RIFF/WAVE payload, skipping auxiliary metadata chunks until `fmt ` and `data` are found.
    public static func parseWAVHeader(_ wavData: Data) -> GemmaWAVInfo? {
        guard validateRIFFHeader(wavData) else { return nil }

        var format: (sampleRate: Int, channelCount: Int, bitDepth: Int)?
        var pcmData: Data?
        var offset = 12

        while offset + 8 <= wavData.count {
            guard let bounds = readSubchunkBounds(in: wavData, at: offset) else { return nil }
            if matchesTag(fmtChunkID, in: wavData, at: offset) {
                format = parseFormatChunk(from: wavData, payloadStart: bounds.payloadStart, length: bounds.size)
                if format == nil { return nil }
            } else if matchesTag(dataChunkID, in: wavData, at: offset) {
                let base = wavData.startIndex
                pcmData = Data(wavData[(base + bounds.payloadStart)..<(base + bounds.payloadStart + bounds.size)])
            }
            if let format, let pcmData {
                return GemmaWAVInfo(
                    sampleRate: format.sampleRate, channelCount: format.channelCount,
                    bitDepth: format.bitDepth, pcmData: pcmData
                )
            }
            offset = bounds.nextOffset
        }

        return nil
    }

    /// Computes playback duration in seconds for a valid PCM WAV payload, or `0` if invalid.
    public static func durationSeconds(forWAVData wavData: Data) -> Double {
        guard let info = parseWAVHeader(wavData),
              let rate = bytesPerSecond(
                  sampleRate: info.sampleRate, channelCount: info.channelCount, bitDepth: info.bitDepth
              ) else { return 0 }
        return Double(info.pcmData.count) / Double(rate)
    }

    /// Splits a WAV recording into standalone frame-aligned chunks capped at `maxDurationSeconds`.
    public static func chunkWAVData(
        _ wavData: Data, maxDurationSeconds: Int = GemmaAudioFormatSpec.maxClipDurationSeconds
    ) -> [GemmaAudioClip] {
        guard let info = parseWAVHeader(wavData), !info.pcmData.isEmpty else { return [] }
        let clampedSeconds = max(1, maxDurationSeconds)
        let bytesPerFrame = info.channelCount * (info.bitDepth / 8)
        guard bytesPerFrame > 0,
              let bps = bytesPerSecond(
                  sampleRate: info.sampleRate, channelCount: info.channelCount, bitDepth: info.bitDepth
              ) else { return [] }

        let totalBytes = info.pcmData.count
        let payloadMul = clampedSeconds.multipliedReportingOverflow(by: bps)
        let maxPayloadBytes = (payloadMul.overflow || payloadMul.partialValue >= totalBytes)
            ? totalBytes
            : max(bytesPerFrame, (payloadMul.partialValue / bytesPerFrame) * bytesPerFrame)
        let totalChunks = (totalBytes - 1) / maxPayloadBytes + 1
        let base = info.pcmData.startIndex

        return (0..<totalChunks).map { chunkIndex in
            let start = chunkIndex * maxPayloadBytes
            let end = min(totalBytes, start + maxPayloadBytes)
            let chunkPCM = Data(info.pcmData[(base + start)..<(base + end)])
            let chunkWAV = makeWAVData(
                fromPCM16Data: chunkPCM, sampleRate: info.sampleRate,
                channelCount: info.channelCount, bitDepth: info.bitDepth
            )
            return GemmaAudioClip(
                wavData: chunkWAV, durationSeconds: Double(chunkPCM.count) / Double(bps),
                sampleRate: info.sampleRate, channelCount: info.channelCount,
                chunkIndex: chunkIndex, totalChunks: totalChunks
            )
        }
    }

    private static func validateRIFFHeader(_ wavData: Data) -> Bool {
        wavData.count >= 12
            && matchesTag(riffSignature, in: wavData, at: 0)
            && matchesTag(waveSignature, in: wavData, at: 8)
    }

    private static func readSubchunkBounds(
        in wavData: Data, at offset: Int
    ) -> (payloadStart: Int, size: Int, nextOffset: Int)? {
        let size = Int(readUInt32LE(from: wavData, at: offset + 4))
        let payloadStart = offset + 8
        guard size >= 0, size <= wavData.count - payloadStart else { return nil }
        let paddedEnd = payloadStart + size + (size % 2)
        return (payloadStart, size, paddedEnd <= wavData.count ? paddedEnd : (payloadStart + size))
    }

    private static func bytesPerSecond(sampleRate: Int, channelCount: Int, bitDepth: Int) -> Int? {
        guard sampleRate > 0, channelCount > 0, bitDepth >= 8, bitDepth % 8 == 0 else { return nil }
        let frameMul = channelCount.multipliedReportingOverflow(by: bitDepth / 8)
        guard !frameMul.overflow, frameMul.partialValue > 0 else { return nil }
        let rateMul = sampleRate.multipliedReportingOverflow(by: frameMul.partialValue)
        guard !rateMul.overflow, rateMul.partialValue > 0 else { return nil }
        return rateMul.partialValue
    }

    private static func parseFormatChunk(
        from data: Data, payloadStart: Int, length: Int
    ) -> (sampleRate: Int, channelCount: Int, bitDepth: Int)? {
        guard length >= 16 else { return nil }
        let audioFormat = Int(readUInt16LE(from: data, at: payloadStart))
        let channelCount = Int(readUInt16LE(from: data, at: payloadStart + 2))
        let sampleRate = Int(readUInt32LE(from: data, at: payloadStart + 4))
        let bitDepth = Int(readUInt16LE(from: data, at: payloadStart + 14))
        guard audioFormat == 1,
              bytesPerSecond(sampleRate: sampleRate, channelCount: channelCount, bitDepth: bitDepth) != nil else {
            return nil
        }
        return (sampleRate, channelCount, bitDepth)
    }

    private static func matchesTag(_ tag: [UInt8], in data: Data, at offset: Int) -> Bool {
        guard offset >= 0, offset + 4 <= data.count else { return false }
        let base = data.startIndex + offset
        return data[base] == tag[0] && data[base + 1] == tag[1]
            && data[base + 2] == tag[2] && data[base + 3] == tag[3]
    }

    private static func readUInt16LE(from data: Data, at offset: Int) -> UInt16 {
        let base = data.startIndex + offset
        return UInt16(data[base]) | (UInt16(data[base + 1]) << 8)
    }

    private static func readUInt32LE(from data: Data, at offset: Int) -> UInt32 {
        let base = data.startIndex + offset
        let b0 = UInt32(data[base])
        let b1 = UInt32(data[base + 1]) << 8
        let b2 = UInt32(data[base + 2]) << 16
        let b3 = UInt32(data[base + 3]) << 24
        return b0 | b1 | b2 | b3
    }

    private static func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }
}

/// Observable lifecycle state of `GemmaAudioRecorder`.
public enum GemmaAudioRecordingState: Equatable, Sendable {
    case idle
    case recording(elapsedSeconds: Int, remainingSeconds: Int)
    case finished([GemmaAudioClip])
    case permissionDenied
    case failed(String)
}

/// Typed errors produced by `GemmaAudioRecordingSession` and `GemmaAudioRecorder`.
public enum GemmaAudioRecorderError: Error, LocalizedError, Equatable, Sendable {
    case permissionDenied
    case sessionUnavailable
    case recordingNotStarted
    case emptyRecording
    case recordingFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied: "Microphone permission is required to record audio."
        case .sessionUnavailable: "Audio recording session is unavailable on this device."
        case .recordingNotStarted: "No active audio recording session was started."
        case .emptyRecording: "No audio samples were captured during the recording."
        case .recordingFailed(let message): message
        }
    }
}

/// Thread-safe abstraction over platform microphone recording.
public protocol GemmaAudioRecordingSession: Sendable {
    func requestMicrophonePermission() async -> Bool
    func startRecording(to fileURL: URL) throws
    func stopRecording() throws -> Data
    func cancelRecording()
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
                try? audioSession.setActive(false, options: .notifyOthersOnDeactivation)
                try? FileManager.default.removeItem(at: fileURL)
                throw error
            }
        }
        #else
        throw GemmaAudioRecorderError.sessionUnavailable
        #endif
    }

    public func stopRecording() throws -> Data {
        #if canImport(AVFoundation)
        return try lock.withLock {
            guard let activeRecorder = recorder, let fileURL = activeFileURL else {
                throw GemmaAudioRecorderError.recordingNotStarted
            }
            recorder = nil
            activeFileURL = nil

            activeRecorder.stop()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            defer { try? FileManager.default.removeItem(at: fileURL) }

            let data: Data
            do { data = try Data(contentsOf: fileURL) } catch {
                throw GemmaAudioRecorderError.recordingFailed(error.localizedDescription)
            }
            guard !data.isEmpty else { throw GemmaAudioRecorderError.emptyRecording }
            return data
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
    private func cleanUpLockedRecorder() {
        let hadActiveSession = recorder != nil || activeFileURL != nil
        recorder?.stop()
        recorder = nil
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
    public let maxDurationSeconds: Int
    public var onAutoStop: (([GemmaAudioClip]) -> Void)?

    public var remainingSeconds: Int { max(0, maxDurationSeconds - elapsedSeconds) }

    public var isRecording: Bool {
        if case .recording = state { return true }
        return false
    }

    private let session: any GemmaAudioRecordingSession
    private let tickIntervalNanoseconds: UInt64
    private var countdownTask: Task<Void, Never>?
    private var isStartingRecording = false

    public init(
        session: any GemmaAudioRecordingSession = LiveAVAudioRecordingSession(),
        maxDurationSeconds: Int = GemmaAudioFormatSpec.maxClipDurationSeconds,
        tickIntervalNanoseconds: UInt64 = 1_000_000_000
    ) {
        self.session = session
        self.maxDurationSeconds = max(1, maxDurationSeconds)
        self.tickIntervalNanoseconds = max(1, tickIntervalNanoseconds)
    }

    deinit { session.cancelRecording() }

    /// Requests microphone access, starts capturing WAV audio, and begins the countdown timer.
    public func startRecording() async -> Bool {
        guard !isRecording, !isStartingRecording else { return false }
        isStartingRecording = true
        defer { isStartingRecording = false }

        let granted = await session.requestMicrophonePermission()
        guard isStartingRecording, !isRecording, !Task.isCancelled else { return false }
        guard granted else {
            elapsedSeconds = 0
            state = .permissionDenied
            return false
        }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("gemma_recording_\(UUID().uuidString)")
            .appendingPathExtension("wav")

        do { try session.startRecording(to: fileURL) } catch {
            elapsedSeconds = 0
            state = .failed(error.localizedDescription)
            return false
        }

        elapsedSeconds = 0
        state = .recording(elapsedSeconds: 0, remainingSeconds: maxDurationSeconds)
        startCountdownTask()
        return true
    }

    /// Stops an active recording, chunks the resulting WAV payload, and updates `state`.
    @discardableResult
    public func stopRecording() -> [GemmaAudioClip] {
        countdownTask?.cancel()
        countdownTask = nil
        guard isRecording else { return [] }

        do {
            let wavData = try session.stopRecording()
            let clips = GemmaAudioWAVProcessor.chunkWAVData(wavData, maxDurationSeconds: maxDurationSeconds)
            if clips.isEmpty {
                state = .failed(GemmaAudioRecorderError.emptyRecording.localizedDescription)
            } else {
                state = .finished(clips)
            }
            return clips
        } catch {
            state = .failed(error.localizedDescription)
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
}
