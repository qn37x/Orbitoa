#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
#if canImport(ImageIO)
import ImageIO
#endif
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif
import XCTest

@testable import OrbitoaApp

private final class LockedBox<Value>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: Value
    init(_ initialValue: Value) { storage = initialValue }
    func get() -> Value { lock.withLock { storage } }
    func set(_ newValue: Value) { lock.withLock { storage = newValue } }
}

private final class ExpectationSignal: @unchecked Sendable {
    private let expectation: XCTestExpectation
    init(_ expectation: XCTestExpectation) { self.expectation = expectation }
    func fulfill() { expectation.fulfill() }
}

private final class MockAudioRecordingSession: GemmaAudioRecordingSession, @unchecked Sendable {
    private let lock = NSLock()
    let isAuthorized: Bool
    let wavDataToReturn: Data
    let startError: Error?
    let stopError: Error?
    let permissionDelayNanoseconds: UInt64
    private var _requestPermissionCalls = 0
    private var _startedURLs: [URL] = []
    private var _stopCalls = 0
    private var _cancelCalls = 0

    var requestPermissionCalls: Int { lock.withLock { _requestPermissionCalls } }
    var startedURLs: [URL] { lock.withLock { _startedURLs } }
    var stopCalls: Int { lock.withLock { _stopCalls } }
    var cancelCalls: Int { lock.withLock { _cancelCalls } }

    init(
        isAuthorized: Bool = true, wavDataToReturn: Data = Data(),
        startError: Error? = nil, stopError: Error? = nil, permissionDelayNanoseconds: UInt64 = 0
    ) {
        self.isAuthorized = isAuthorized
        self.wavDataToReturn = wavDataToReturn
        self.startError = startError
        self.stopError = stopError
        self.permissionDelayNanoseconds = permissionDelayNanoseconds
    }

    func requestMicrophonePermission() async -> Bool {
        lock.withLock { _requestPermissionCalls += 1 }
        if permissionDelayNanoseconds > 0 { try? await Task.sleep(nanoseconds: permissionDelayNanoseconds) }
        return isAuthorized
    }

    func startRecording(to fileURL: URL) throws {
        try lock.withLock {
            if let startError { throw startError }
            _startedURLs.append(fileURL)
        }
    }

    func stopRecording() throws -> Data {
        try lock.withLock {
            _stopCalls += 1
            if let stopError { throw stopError }
            return wavDataToReturn
        }
    }

    func cancelRecording() { lock.withLock { _cancelCalls += 1 } }
}

private struct RecorderSnapshot {
    let elapsed: Int
    let remaining: Int
    let isRecording: Bool
    let state: GemmaAudioRecordingState
}

final class GemmaAudioMediaTests: XCTestCase {
    private func makePCMData(seconds: Double, bytesPerSecond: Int = 32_000) -> Data {
        let totalBytes = Int((seconds * Double(bytesPerSecond)).rounded())
        var data = Data(repeating: 0x2A, count: totalBytes)
        if totalBytes >= 4 {
            data[0] = 0x11; data[1] = 0x22; data[totalBytes - 2] = 0x77; data[totalBytes - 1] = 0x88
        }
        return data
    }

    private func appendLE(_ value: UInt32, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    func testAudioFormatSpecConstantsAndRecorderSettings() {
        XCTAssertEqual(GemmaAudioFormatSpec.sampleRate, 16_000)
        XCTAssertEqual(GemmaAudioFormatSpec.channelCount, 1)
        XCTAssertEqual(GemmaAudioFormatSpec.bitDepth, 16)
        XCTAssertEqual(GemmaAudioFormatSpec.bytesPerSample, 2)
        XCTAssertEqual(GemmaAudioFormatSpec.bytesPerSecond, 32_000)
        XCTAssertEqual(GemmaAudioFormatSpec.maxClipDurationSeconds, 30)
        XCTAssertEqual(GemmaAudioFormatSpec.maxChunkPayloadBytes, 960_000)
        XCTAssertEqual(GemmaAudioFormatSpec.chunkDurationSeconds, 28)
        XCTAssertEqual(GemmaAudioFormatSpec.defaultChunkOverlapSeconds, 1.0, accuracy: 0.001)
        XCTAssertEqual(GemmaAudioFormatSpec.maxRecordingDurationSeconds, 600)

        let settings = GemmaAudioFormatSpec.recorderSettings
        #if canImport(AVFoundation)
        XCTAssertEqual(settings[AVFormatIDKey] as? Int, Int(kAudioFormatLinearPCM))
        XCTAssertEqual(settings[AVSampleRateKey] as? Double, 16_000)
        XCTAssertEqual(settings[AVNumberOfChannelsKey] as? Int, 1)
        XCTAssertEqual(settings[AVLinearPCMBitDepthKey] as? Int, 16)
        XCTAssertEqual(settings[AVLinearPCMIsBigEndianKey] as? Bool, false)
        XCTAssertEqual(settings[AVLinearPCMIsFloatKey] as? Bool, false)
        #else
        XCTAssertTrue(settings.isEmpty)
        #endif
    }

    func testWAVHeaderRoundtripAndOverflowSafety() throws {
        let pcm = makePCMData(seconds: 0.25)
        let wav = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: pcm)
        XCTAssertEqual(wav.count, 44 + pcm.count)
        XCTAssertEqual(String(bytes: wav.prefix(4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(bytes: wav[8..<12], encoding: .ascii), "WAVE")

        let info = try XCTUnwrap(GemmaAudioWAVProcessor.parseWAVHeader(wav))
        XCTAssertEqual(info.sampleRate, 16_000)
        XCTAssertEqual(info.channelCount, 1)
        XCTAssertEqual(info.bitDepth, 16)
        XCTAssertEqual(info.pcmData, pcm)

        let normalizedWAV = GemmaAudioWAVProcessor.makeWAVData(
            fromPCM16Data: Data([1, 2]), sampleRate: 16_000, channelCount: 1, bitDepth: 12
        )
        XCTAssertEqual(try XCTUnwrap(GemmaAudioWAVProcessor.parseWAVHeader(normalizedWAV)).bitDepth, 8)
        let maxDurationChunks = GemmaAudioWAVProcessor.chunkWAVData(wav, maxDurationSeconds: Int.max)
        XCTAssertEqual(maxDurationChunks.count, 1)
        XCTAssertEqual(maxDurationChunks.first?.durationSeconds ?? 0, 0.25, accuracy: 0.001)
    }

    func testParseWAVHeaderSkipsMetadataChunksAndRejectsMalformedData() throws {
        let pcm = makePCMData(seconds: 0.1)
        let baseWAV = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: pcm)
        var withExtras = Data([0x52, 0x49, 0x46, 0x46])
        appendLE(0, to: &withExtras)
        withExtras.append(contentsOf: [0x57, 0x41, 0x56, 0x45])
        withExtras.append(contentsOf: Array("JUNK".utf8))
        appendLE(5, to: &withExtras)
        withExtras.append(contentsOf: [1, 2, 3, 4, 5, 0])
        withExtras.append(baseWAV[12..<36])
        withExtras.append(contentsOf: Array("LIST".utf8))
        appendLE(4, to: &withExtras)
        withExtras.append(contentsOf: Array("INFO".utf8))
        withExtras.append(baseWAV[36...])

        let parsed = try XCTUnwrap(GemmaAudioWAVProcessor.parseWAVHeader(withExtras))
        XCTAssertEqual(parsed.sampleRate, 16_000)
        XCTAssertEqual(parsed.channelCount, 1)
        XCTAssertEqual(parsed.bitDepth, 16)
        XCTAssertEqual(parsed.pcmData, pcm)

        XCTAssertNil(GemmaAudioWAVProcessor.parseWAVHeader(Data()))
        XCTAssertNil(GemmaAudioWAVProcessor.parseWAVHeader(Data([0x52, 0x49, 0x46, 0x46])))
        XCTAssertNil(GemmaAudioWAVProcessor.parseWAVHeader(Data("NOTARIFFWAVE".utf8)))
        XCTAssertNil(GemmaAudioWAVProcessor.parseWAVHeader(Data(baseWAV.prefix(35))))
        XCTAssertNil(GemmaAudioWAVProcessor.parseWAVHeader(Data(baseWAV.dropLast(10))))
        var badFormat = baseWAV
        badFormat[20] = 3
        XCTAssertNil(GemmaAudioWAVProcessor.parseWAVHeader(badFormat))
    }

    func testDurationSecondsAndChunkingBoundaries() throws {
        XCTAssertEqual(GemmaAudioWAVProcessor.durationSeconds(forWAVData: Data()), 0)
        XCTAssertTrue(GemmaAudioWAVProcessor.chunkWAVData(Data()).isEmpty)
        let emptyWAV = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data())
        XCTAssertEqual(GemmaAudioWAVProcessor.durationSeconds(forWAVData: emptyWAV), 0)
        XCTAssertTrue(GemmaAudioWAVProcessor.chunkWAVData(emptyWAV).isEmpty)

        let wav15 = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: makePCMData(seconds: 15))
        XCTAssertEqual(GemmaAudioWAVProcessor.durationSeconds(forWAVData: wav15), 15.0, accuracy: 0.001)
        let chunks15 = GemmaAudioWAVProcessor.chunkWAVData(wav15)
        XCTAssertEqual(chunks15.count, 1)
        XCTAssertEqual(chunks15[0].chunkIndex, 0)
        XCTAssertEqual(chunks15[0].totalChunks, 1)

        let wav30 = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: makePCMData(seconds: 30))
        XCTAssertEqual(GemmaAudioWAVProcessor.chunkWAVData(wav30).count, 1)
        let chunks31 = GemmaAudioWAVProcessor.chunkWAVData(
            GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: makePCMData(seconds: 31))
        )
        XCTAssertEqual(chunks31.count, 2)
        XCTAssertEqual(chunks31[0].durationSeconds, 30.0, accuracy: 0.001)
        XCTAssertEqual(chunks31[1].durationSeconds, 1.0, accuracy: 0.001)

        let pcm75 = makePCMData(seconds: 75)
        let chunks75 = GemmaAudioWAVProcessor.chunkWAVData(GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: pcm75))
        XCTAssertEqual(chunks75.map(\.durationSeconds), [30.0, 30.0, 15.0])
        XCTAssertEqual(chunks75.map(\.chunkIndex), [0, 1, 2])
        XCTAssertEqual(chunks75.map(\.totalChunks), [3, 3, 3])
        var reconstructedPCM = Data()
        for clip in chunks75 {
            let parsed = try XCTUnwrap(GemmaAudioWAVProcessor.parseWAVHeader(clip.wavData))
            XCTAssertEqual(parsed.sampleRate, 16_000)
            XCTAssertEqual(parsed.channelCount, 1)
            reconstructedPCM.append(parsed.pcmData)
        }
        XCTAssertEqual(reconstructedPCM, pcm75)
    }

    func testRecorderPermissionDeniedStartStopCancelAndReentrancy() async {
        let deniedSession = MockAudioRecordingSession(isAuthorized: false)
        let deniedRecorder = await MainActor.run { GemmaAudioRecorder(session: deniedSession) }
        let asyncResult1 = await deniedRecorder.startRecording()
        XCTAssertFalse(asyncResult1)
        let deniedState = await MainActor.run { (deniedRecorder.state, deniedRecorder.isRecording) }
        XCTAssertEqual(deniedState.0, .permissionDenied)
        XCTAssertFalse(deniedState.1)
        XCTAssertTrue(deniedSession.startedURLs.isEmpty)

        let wav = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: makePCMData(seconds: 1.5))
        let session = MockAudioRecordingSession(isAuthorized: true, wavDataToReturn: wav)
        let recorder = await MainActor.run { GemmaAudioRecorder(session: session) }
        let asyncResult2 = await recorder.startRecording()
        XCTAssertTrue(asyncResult2)
        XCTAssertEqual(session.startedURLs.first?.pathExtension, "wav")

        let clips = await MainActor.run { recorder.stopRecording() }
        XCTAssertEqual(clips.count, 1)
        XCTAssertEqual(clips[0].durationSeconds, 1.5, accuracy: 0.001)
        let isStillRecording = await MainActor.run { recorder.isRecording }
        let finishedState = await MainActor.run { recorder.state }
        let secondStopClips = await MainActor.run { recorder.stopRecording() }
        XCTAssertFalse(isStillRecording)
        XCTAssertEqual(finishedState, .finished(clips))
        XCTAssertTrue(secondStopClips.isEmpty)

        let asyncResult3 = await recorder.startRecording()
        XCTAssertTrue(asyncResult3)
        await MainActor.run { recorder.cancelRecording() }
        let cancelled = await MainActor.run { (recorder.state, recorder.elapsedSeconds) }
        XCTAssertEqual(cancelled.0, .idle)
        XCTAssertEqual(cancelled.1, 0)
        XCTAssertEqual(session.cancelCalls, 1)

        let slowSession = MockAudioRecordingSession(
            isAuthorized: true, wavDataToReturn: wav, permissionDelayNanoseconds: 40_000_000
        )
        let slowRecorder = await MainActor.run { GemmaAudioRecorder(session: slowSession) }
        async let firstAttempt = slowRecorder.startRecording()
        try? await Task.sleep(nanoseconds: 5_000_000)
        let asyncResult4 = await slowRecorder.startRecording()
        XCTAssertFalse(asyncResult4)
        let asyncResult5 = await firstAttempt
        XCTAssertTrue(asyncResult5)
        XCTAssertEqual(slowSession.requestPermissionCalls, 1)
        XCTAssertEqual(slowSession.startedURLs.count, 1)

        let cancelSession = MockAudioRecordingSession(isAuthorized: true, permissionDelayNanoseconds: 40_000_000)
        let cancelRecorder = await MainActor.run { GemmaAudioRecorder(session: cancelSession) }
        async let cancelledAttempt = cancelRecorder.startRecording()
        try? await Task.sleep(nanoseconds: 5_000_000)
        await MainActor.run { cancelRecorder.cancelRecording() }
        let asyncResult6 = await cancelledAttempt
        XCTAssertFalse(asyncResult6)
        XCTAssertTrue(cancelSession.startedURLs.isEmpty)
        let afterCancelState = await MainActor.run { cancelRecorder.state }
        XCTAssertEqual(afterCancelState, .idle)
    }

    func testRecorderAutoStopAtMaxDurationAndErrorHandling() async {
        let wav = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: makePCMData(seconds: 2))
        let session = MockAudioRecordingSession(isAuthorized: true, wavDataToReturn: wav)
        let autoStopExpectation = expectation(description: "Auto-stop invoked at max duration")
        let signal = ExpectationSignal(autoStopExpectation)
        let clipsBox = LockedBox<[GemmaAudioClip]>([])

        let recorder = await MainActor.run {
            let instance = GemmaAudioRecorder(session: session, maxDurationSeconds: 2, tickIntervalNanoseconds: 5_000_000)
            instance.onAutoStop = { clips in clipsBox.set(clips); signal.fulfill() }
            return instance
        }
        let asyncResult7 = await recorder.startRecording()
        XCTAssertTrue(asyncResult7)
        await fulfillment(of: [autoStopExpectation], timeout: 2.0)

        let capturedClips = clipsBox.get()
        let snapshot = await MainActor.run {
            RecorderSnapshot(
                elapsed: recorder.elapsedSeconds, remaining: recorder.remainingSeconds,
                isRecording: recorder.isRecording, state: recorder.state
            )
        }
        XCTAssertEqual(snapshot.elapsed, 2)
        XCTAssertEqual(snapshot.remaining, 0)
        XCTAssertFalse(snapshot.isRecording)
        XCTAssertEqual(capturedClips.count, 1)
        XCTAssertEqual(snapshot.state, .finished(capturedClips))

        let startFailRecorder = await MainActor.run {
            GemmaAudioRecorder(session: MockAudioRecordingSession(startError: GemmaAudioRecorderError.sessionUnavailable))
        }
        let asyncResult8 = await startFailRecorder.startRecording()
        XCTAssertFalse(asyncResult8)
        let startFailState = await MainActor.run { startFailRecorder.state }
        XCTAssertEqual(startFailState, .failed(GemmaAudioRecorderError.sessionUnavailable.localizedDescription))

        let stopFailRecorder = await MainActor.run {
            GemmaAudioRecorder(
                session: MockAudioRecordingSession(stopError: GemmaAudioRecorderError.recordingFailed("Disk full"))
            )
        }
        let asyncResult9 = await stopFailRecorder.startRecording()
        XCTAssertTrue(asyncResult9)
        let stopFailResult = await MainActor.run { (stopFailRecorder.stopRecording(), stopFailRecorder.state) }
        XCTAssertTrue(stopFailResult.0.isEmpty)
        if case .failed(let message) = stopFailResult.1 {
            XCTAssertFalse(message.isEmpty)
            XCTAssertEqual(message, GemmaAudioRecorderError.recordingFailed("Disk full").localizedDescription)
        } else {
            XCTFail("Expected .failed state after stop failure")
        }

        let emptyWavRecorder = await MainActor.run {
            GemmaAudioRecorder(
                session: MockAudioRecordingSession(wavDataToReturn: GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data()))
            )
        }
        let asyncResult10 = await emptyWavRecorder.startRecording()
        XCTAssertTrue(asyncResult10)
        let emptyResult = await MainActor.run { (emptyWavRecorder.stopRecording(), emptyWavRecorder.state) }
        XCTAssertTrue(emptyResult.0.isEmpty)
        XCTAssertEqual(emptyResult.1, .failed(GemmaAudioRecorderError.emptyRecording.localizedDescription))
    }
}

final class GemmaAudioChunkingTests: XCTestCase {
    func testComputeChunkFrameRangesAndOverlapChunking() throws {
        XCTAssertTrue(GemmaAudioWAVProcessor.computeChunkFrameRanges(totalFrames: 0, sampleRate: 16_000).isEmpty)
        XCTAssertTrue(GemmaAudioWAVProcessor.computeChunkFrameRanges(totalFrames: 100, sampleRate: 0).isEmpty)

        let single = GemmaAudioWAVProcessor.computeChunkFrameRanges(totalFrames: 100, sampleRate: 16_000)
        XCTAssertEqual(single, [GemmaAudioChunkRange(startFrame: 0, frameCount: 100, chunkIndex: 0, totalChunks: 1)])

        let exactEnd = GemmaAudioWAVProcessor.computeChunkFrameRanges(
            totalFrames: 55 * 16_000, sampleRate: 16_000, chunkDurationSeconds: 28, overlapSeconds: 1.0
        )
        XCTAssertEqual(exactEnd, [
            GemmaAudioChunkRange(startFrame: 0, frameCount: 28 * 16_000, chunkIndex: 0, totalChunks: 2),
            GemmaAudioChunkRange(startFrame: 27 * 16_000, frameCount: 28 * 16_000, chunkIndex: 1, totalChunks: 2)
        ])

        let sixty = GemmaAudioWAVProcessor.computeChunkFrameRanges(
            totalFrames: 60 * 16_000, sampleRate: 16_000, chunkDurationSeconds: 28, overlapSeconds: 1.0
        )
        XCTAssertEqual(sixty.map(\.startFrame), [0, 27 * 16_000, 54 * 16_000])
        XCTAssertEqual(sixty.map(\.frameCount), [28 * 16_000, 28 * 16_000, 6 * 16_000])

        let wav5 = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data(repeating: 0x1A, count: 5 * 32_000))
        let overlapClips = GemmaAudioWAVProcessor.chunkWAVData(wav5, maxDurationSeconds: 3, overlapSeconds: 1.0)
        XCTAssertEqual(overlapClips.count, 2)
        XCTAssertEqual(overlapClips[0].durationSeconds, 3.0, accuracy: 0.001)
        XCTAssertEqual(overlapClips[1].durationSeconds, 3.0, accuracy: 0.001)
        XCTAssertEqual(overlapClips.map(\.chunkIndex), [0, 1])
        XCTAssertEqual(overlapClips.map(\.totalChunks), [2, 2])
    }

    func testChunkAudioFileAndRecorderDefaults() async throws {
        let wav5 = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data(repeating: 0x2B, count: 5 * 32_000))
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("gemma_chunk_test_\(UUID().uuidString)").appendingPathExtension("wav")
        try wav5.write(to: tempURL)
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let fileClips = try GemmaAudioWAVProcessor.chunkAudioFile(at: tempURL, chunkDurationSeconds: 3, overlapSeconds: 1.0)
        XCTAssertEqual(fileClips.count, 2)
        XCTAssertEqual(fileClips[0].durationSeconds, 3.0, accuracy: 0.001)
        XCTAssertEqual(fileClips[1].durationSeconds, 3.0, accuracy: 0.001)
        for clip in fileClips {
            let parsed = try XCTUnwrap(GemmaAudioWAVProcessor.parseWAVHeader(clip.wavData))
            XCTAssertEqual(parsed.sampleRate, 16_000)
            XCTAssertEqual(parsed.channelCount, 1)
        }

        let formattedDurations = await MainActor.run {
            [
                GemmaAudioRecorder.formattedDuration(-1),
                GemmaAudioRecorder.formattedDuration(5),
                GemmaAudioRecorder.formattedDuration(72),
                GemmaAudioRecorder.formattedDuration(600)
            ]
        }
        XCTAssertEqual(formattedDurations, ["0:00", "0:05", "1:12", "10:00"])

        let wav60 = GemmaAudioWAVProcessor.makeWAVData(fromPCM16Data: Data(repeating: 0x3C, count: 60 * 32_000))
        let recorder = await MainActor.run { GemmaAudioRecorder(session: MockAudioRecordingSession(wavDataToReturn: wav60)) }
        let defaults = await MainActor.run { (recorder.maxDurationSeconds, recorder.chunkDurationSeconds) }
        XCTAssertEqual(defaults.0, 600)
        XCTAssertEqual(defaults.1, 28)
        let defaultOverlap = await MainActor.run { recorder.chunkOverlapSeconds }
        XCTAssertEqual(defaultOverlap, 1.0, accuracy: 0.001)

        let asyncResult11 = await recorder.startRecording()
        XCTAssertTrue(asyncResult11)
        let longClips = await MainActor.run { recorder.stopRecording() }
        XCTAssertEqual(longClips.map(\.durationSeconds), [28.0, 28.0, 6.0])
    }
}

final class GemmaImagePreprocessorTests: XCTestCase {
    func testTargetDimensionsPreservesAspectRatioAndHandlesEdges() {
        let landscape = GemmaImagePreprocessor.targetDimensions(originalWidth: 2400, originalHeight: 1200, maxDimension: 1024)
        XCTAssertEqual(landscape.width, 1024); XCTAssertEqual(landscape.height, 512)
        let portrait = GemmaImagePreprocessor.targetDimensions(originalWidth: 1200, originalHeight: 2400, maxDimension: 1024)
        XCTAssertEqual(portrait.width, 512); XCTAssertEqual(portrait.height, 1024)
        let square = GemmaImagePreprocessor.targetDimensions(originalWidth: 2048, originalHeight: 2048, maxDimension: 1024)
        XCTAssertEqual(square.width, 1024); XCTAssertEqual(square.height, 1024)
        let smaller = GemmaImagePreprocessor.targetDimensions(originalWidth: 800, originalHeight: 600, maxDimension: 1024)
        XCTAssertEqual(smaller.width, 800); XCTAssertEqual(smaller.height, 600)
        let extreme = GemmaImagePreprocessor.targetDimensions(originalWidth: 10_000, originalHeight: 1, maxDimension: 64)
        XCTAssertEqual(extreme.width, 64); XCTAssertEqual(extreme.height, 1)
        XCTAssertEqual(
            GemmaImagePreprocessor.targetDimensions(originalWidth: 0, originalHeight: 100, maxDimension: 1024).width, 0
        )
        XCTAssertEqual(
            GemmaImagePreprocessor.targetDimensions(originalWidth: -50, originalHeight: 100, maxDimension: 1024).height, 0
        )
        XCTAssertEqual(GemmaImagePreprocessor.targetDimensions(originalWidth: 100, originalHeight: 100, maxDimension: 0).width, 0)
    }

    func testPreprocessingConfigClampsBoundsAndRejectsInvalidData() {
        XCTAssertEqual(GemmaImagePreprocessingConfig.defaultConfig.maxDimension, 1024)
        XCTAssertEqual(GemmaImagePreprocessingConfig.defaultConfig.jpegQuality, 0.82, accuracy: 0.0001)
        let clampedLow = GemmaImagePreprocessingConfig(maxDimension: 16, jpegQuality: -0.5)
        XCTAssertEqual(clampedLow.maxDimension, 64); XCTAssertEqual(clampedLow.jpegQuality, 0.1, accuracy: 0.0001)
        let clampedHigh = GemmaImagePreprocessingConfig(maxDimension: 2048, jpegQuality: 2.5)
        XCTAssertEqual(clampedHigh.maxDimension, 2048); XCTAssertEqual(clampedHigh.jpegQuality, 1.0, accuracy: 0.0001)
        let nanQuality = GemmaImagePreprocessingConfig(jpegQuality: .nan)
        XCTAssertEqual(nanQuality.jpegQuality, 0.82, accuracy: 0.0001)
        XCTAssertThrowsError(try GemmaImagePreprocessor.prepareImageData(Data())) {
            XCTAssertEqual($0 as? GemmaImagePreprocessorError, .emptyData)
        }
        XCTAssertThrowsError(try GemmaImagePreprocessor.prepareImageData(Data("not-an-image".utf8))) {
            XCTAssertEqual($0 as? GemmaImagePreprocessorError, .invalidImageData)
        }
    }

    #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
    private func makePNGData(width: Int, height: Int) throws -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = try XCTUnwrap(
            CGContext(
                data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(red: 0.25, green: 0.55, blue: 0.85, alpha: 1.0)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let cgImage = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, cgImage, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    func testPrepareImageDataDownscalesLargePNGToJPEGWithoutUpscalingSmallImages() throws {
        let largePNG = try makePNGData(width: 2400, height: 1200)
        let processed = try GemmaImagePreprocessor.prepareImageData(largePNG)
        XCTAssertEqual(processed.width, 1024); XCTAssertEqual(processed.height, 512)
        XCTAssertEqual(processed.originalByteCount, largePNG.count); XCTAssertFalse(processed.data.isEmpty)
        let jpegSource = try XCTUnwrap(CGImageSourceCreateWithData(processed.data as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(jpegSource) as String?, UTType.jpeg.identifier)
        let decodedImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(jpegSource, 0, nil))
        XCTAssertEqual(decodedImage.width, 1024); XCTAssertEqual(decodedImage.height, 512)
        let smallPNG = try makePNGData(width: 400, height: 300)
        let processedSmall = try GemmaImagePreprocessor.prepareImageData(smallPNG)
        XCTAssertEqual(processedSmall.width, 400); XCTAssertEqual(processedSmall.height, 300)
    }
    #endif
}
