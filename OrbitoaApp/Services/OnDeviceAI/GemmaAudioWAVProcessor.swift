#if canImport(AVFoundation)
import AVFoundation
#endif
import Foundation

/// Audio capture and chunking specification for Gemma on-device multimodal inference.
public enum GemmaAudioFormatSpec: Sendable {
    public static let sampleRate: Double = 16_000
    public static let channelCount: Int = 1
    public static let bitDepth: Int = 16
    public static let bytesPerSample: Int = 2
    public static let bytesPerSecond: Int = 32_000
    public static let maxClipDurationSeconds: Int = 30
    public static let maxChunkPayloadBytes: Int = 960_000
    public static let chunkDurationSeconds: Int = 28
    public static let defaultChunkOverlapSeconds: Double = 1.0
    public static let maxRecordingDurationSeconds: Int = 600

    public static var recorderSettings: [String: Any] {
        #if canImport(AVFoundation)
        [AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: sampleRate, AVNumberOfChannelsKey: channelCount,
         AVLinearPCMBitDepthKey: bitDepth, AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsFloatKey: false]
        #else
        [:]
        #endif
    }
}

/// A standalone WAV audio chunk produced by recording or splitting a longer clip.
public struct GemmaAudioClip: Equatable, Sendable {
    public let wavData: Data; public let durationSeconds: Double
    public let sampleRate: Int; public let channelCount: Int
    public let chunkIndex: Int; public let totalChunks: Int
    public init(
        wavData: Data, durationSeconds: Double, sampleRate: Int, channelCount: Int, chunkIndex: Int, totalChunks: Int
    ) {
        self.wavData = wavData; self.durationSeconds = durationSeconds; self.sampleRate = sampleRate
        self.channelCount = channelCount; self.chunkIndex = chunkIndex; self.totalChunks = totalChunks
    }
}

/// Parsed metadata and raw PCM payload extracted from a RIFF/WAVE container.
public struct GemmaWAVInfo: Equatable, Sendable {
    public let sampleRate: Int; public let channelCount: Int
    public let bitDepth: Int; public let pcmData: Data
    public init(sampleRate: Int, channelCount: Int, bitDepth: Int, pcmData: Data) {
        self.sampleRate = sampleRate; self.channelCount = channelCount; self.bitDepth = bitDepth; self.pcmData = pcmData
    }
}

/// Frame-aligned range metadata describing a single chunk within a longer audio stream.
public struct GemmaAudioChunkRange: Equatable, Sendable {
    public let startFrame: Int; public let frameCount: Int
    public let chunkIndex: Int; public let totalChunks: Int
    public init(startFrame: Int, frameCount: Int, chunkIndex: Int, totalChunks: Int) {
        self.startFrame = startFrame; self.frameCount = frameCount
        self.chunkIndex = chunkIndex; self.totalChunks = totalChunks
    }
}

private struct WAVFormatSpec { let sampleRate: Int; let channelCount: Int; let bitDepth: Int }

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
        var header = Data()
        header.reserveCapacity(44 + pcmData.count)
        header.append(contentsOf: riffSignature)
        appendLE(UInt32(min(Int(UInt32.max) - 36, max(0, pcmData.count)) + 36), to: &header)
        header.append(contentsOf: waveSignature + fmtChunkID)
        appendLE(UInt32(16), to: &header); appendLE(UInt16(1), to: &header)
        appendLE(UInt16(safeChannels), to: &header); appendLE(UInt32(safeRate), to: &header)
        appendLE(UInt32(byteRate), to: &header); appendLE(UInt16(bytesPerFrame), to: &header)
        appendLE(UInt16(safeBitDepth), to: &header)
        header.append(contentsOf: dataChunkID)
        appendLE(UInt32(min(Int(UInt32.max), max(0, pcmData.count))), to: &header)
        header.append(pcmData)
        return header
    }

    /// Parses a RIFF/WAVE payload, skipping auxiliary metadata chunks until `fmt ` and `data` are found.
    public static func parseWAVHeader(_ wavData: Data) -> GemmaWAVInfo? {
        guard wavData.count >= 12,
              matchesTag(riffSignature, in: wavData, at: 0),
              matchesTag(waveSignature, in: wavData, at: 8) else { return nil }
        var format: WAVFormatSpec?
        var pcmData: Data?
        var offset = 12
        while offset + 8 <= wavData.count {
            let size = Int(readLE(UInt32.self, from: wavData, at: offset + 4))
            let payloadStart = offset + 8
            guard size >= 0, size <= wavData.count - payloadStart else { return nil }
            if matchesTag(fmtChunkID, in: wavData, at: offset) {
                format = parseFormatChunk(from: wavData, payloadStart: payloadStart, length: size)
                if format == nil { return nil }
            } else if matchesTag(dataChunkID, in: wavData, at: offset) {
                let start = wavData.startIndex + payloadStart
                pcmData = Data(wavData[start..<(start + size)])
            }
            if let format, let pcmData {
                return GemmaWAVInfo(
                    sampleRate: format.sampleRate, channelCount: format.channelCount,
                    bitDepth: format.bitDepth, pcmData: pcmData
                )
            }
            let paddedEnd = payloadStart + size + (size % 2)
            offset = paddedEnd <= wavData.count ? paddedEnd : (payloadStart + size)
        }
        return nil
    }

    /// Computes playback duration in seconds for a valid PCM WAV payload, or `0` if invalid.
    public static func durationSeconds(forWAVData wavData: Data) -> Double {
        guard let info = parseWAVHeader(wavData),
              let rate = bytesPerSecond(sampleRate: info.sampleRate, channelCount: info.channelCount, bitDepth: info.bitDepth)
        else { return 0 }
        return Double(info.pcmData.count) / Double(rate)
    }

    /// Computes frame-aligned chunk ranges with optional overlap without allocating audio buffers.
    public static func computeChunkFrameRanges(
        totalFrames: Int, sampleRate: Int,
        chunkDurationSeconds: Int = GemmaAudioFormatSpec.chunkDurationSeconds,
        overlapSeconds: Double = GemmaAudioFormatSpec.defaultChunkOverlapSeconds
    ) -> [GemmaAudioChunkRange] {
        guard totalFrames > 0, sampleRate > 0 else { return [] }
        let frameMul = max(1, chunkDurationSeconds).multipliedReportingOverflow(by: sampleRate)
        let chunkFrames = frameMul.overflow ? Int.max : max(1, frameMul.partialValue)
        if totalFrames <= chunkFrames {
            return [GemmaAudioChunkRange(startFrame: 0, frameCount: totalFrames, chunkIndex: 0, totalChunks: 1)]
        }
        let safeOverlap = overlapSeconds.isFinite && overlapSeconds > 0 ? overlapSeconds : 0.0
        let rawOverlapDouble = (safeOverlap * Double(sampleRate)).rounded()
        let rawOverlap = rawOverlapDouble >= Double(Int.max) ? Int.max : max(0, Int(rawOverlapDouble))
        let stride = max(1, chunkFrames - min(rawOverlap, max(0, chunkFrames - 1)))
        var rawRanges: [(start: Int, count: Int)] = []
        var start = 0
        while start < totalFrames {
            let count = min(chunkFrames, totalFrames - start)
            rawRanges.append((start, count))
            if start + count >= totalFrames { break }
            start += stride
        }
        return rawRanges.enumerated().map { index, item in
            GemmaAudioChunkRange(startFrame: item.start, frameCount: item.count, chunkIndex: index, totalChunks: rawRanges.count)
        }
    }

    /// Splits a WAV recording into standalone frame-aligned chunks with optional overlap.
    public static func chunkWAVData(
        _ wavData: Data, maxDurationSeconds: Int = GemmaAudioFormatSpec.maxClipDurationSeconds, overlapSeconds: Double = 0.0
    ) -> [GemmaAudioClip] {
        guard let info = parseWAVHeader(wavData), !info.pcmData.isEmpty else { return [] }
        let bytesPerFrame = info.channelCount * (info.bitDepth / 8)
        guard bytesPerFrame > 0,
              let bps = bytesPerSecond(sampleRate: info.sampleRate, channelCount: info.channelCount, bitDepth: info.bitDepth)
        else { return [] }
        let totalBytes = info.pcmData.count
        let totalFrames = totalBytes / bytesPerFrame
        guard totalFrames > 0 else { return [] }
        let ranges = computeChunkFrameRanges(
            totalFrames: totalFrames, sampleRate: info.sampleRate,
            chunkDurationSeconds: maxDurationSeconds, overlapSeconds: overlapSeconds
        )
        let base = info.pcmData.startIndex
        return ranges.map { range in
            let startByte = range.startFrame * bytesPerFrame
            let endByte = min(totalBytes, startByte + (range.frameCount * bytesPerFrame))
            let chunkPCM = Data(info.pcmData[(base + startByte)..<(base + endByte)])
            let chunkWAV = makeWAVData(
                fromPCM16Data: chunkPCM, sampleRate: info.sampleRate, channelCount: info.channelCount, bitDepth: info.bitDepth
            )
            return GemmaAudioClip(
                wavData: chunkWAV, durationSeconds: Double(chunkPCM.count) / Double(bps), sampleRate: info.sampleRate,
                channelCount: info.channelCount, chunkIndex: range.chunkIndex, totalChunks: range.totalChunks
            )
        }
    }

    /// Streams bounded chunks from a recorded audio file on disk without loading the entire file into RAM.
    public static func chunkAudioFile(
        at fileURL: URL, chunkDurationSeconds: Int = GemmaAudioFormatSpec.chunkDurationSeconds,
        overlapSeconds: Double = GemmaAudioFormatSpec.defaultChunkOverlapSeconds
    ) throws -> [GemmaAudioClip] {
        #if canImport(AVFoundation)
        let inputFile = try AVAudioFile(forReading: fileURL)
        let readFormat = inputFile.processingFormat
        let sampleRate = Int(readFormat.sampleRate.rounded()); let channelCount = Int(readFormat.channelCount)
        let ranges = computeChunkFrameRanges(
            totalFrames: Int(inputFile.length), sampleRate: sampleRate,
            chunkDurationSeconds: chunkDurationSeconds, overlapSeconds: overlapSeconds
        )
        guard !ranges.isEmpty else { return [] }
        let outputSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: readFormat.sampleRate,
            AVNumberOfChannelsKey: channelCount, AVLinearPCMBitDepthKey: GemmaAudioFormatSpec.bitDepth,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        let rawChunks = try ranges.compactMap {
            try exportChunkWAVData(
                from: inputFile, readFormat: readFormat, outputSettings: outputSettings,
                startFrame: $0.startFrame, frameCount: $0.frameCount
            )
        }
        return rawChunks.enumerated().map { index, chunk in
            GemmaAudioClip(
                wavData: chunk.wavData, durationSeconds: Double(chunk.frameCount) / readFormat.sampleRate,
                sampleRate: sampleRate, channelCount: channelCount, chunkIndex: index, totalChunks: rawChunks.count
            )
        }
        #else
        let data = try Data(contentsOf: fileURL)
        return chunkWAVData(data, maxDurationSeconds: chunkDurationSeconds, overlapSeconds: overlapSeconds)
        #endif
    }

    #if canImport(AVFoundation)
    private static func exportChunkWAVData(
        from inputFile: AVAudioFile, readFormat: AVAudioFormat, outputSettings: [String: Any], startFrame: Int, frameCount: Int
    ) throws -> (wavData: Data, frameCount: Int)? {
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: readFormat, frameCapacity: AVAudioFrameCount(frameCount))
        else { return nil }
        inputFile.framePosition = AVAudioFramePosition(startFrame)
        try inputFile.read(into: buffer, frameCount: AVAudioFrameCount(frameCount))
        let actualFrames = Int(buffer.frameLength)
        guard actualFrames > 0 else { return nil }
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("gemma_chunk_\(UUID().uuidString)").appendingPathExtension("wav")
        defer { try? FileManager.default.removeItem(at: tempURL) }
        do {
            let outputFile = try AVAudioFile(
                forWriting: tempURL, settings: outputSettings,
                commonFormat: readFormat.commonFormat, interleaved: readFormat.isInterleaved
            )
            try outputFile.write(from: buffer)
            outputFile.close()
        }
        return (try Data(contentsOf: tempURL), actualFrames)
    }
    #endif

    private static func bytesPerSecond(sampleRate: Int, channelCount: Int, bitDepth: Int) -> Int? {
        guard sampleRate > 0, channelCount > 0, bitDepth >= 8, bitDepth % 8 == 0 else { return nil }
        let frameMul = channelCount.multipliedReportingOverflow(by: bitDepth / 8)
        guard !frameMul.overflow, frameMul.partialValue > 0 else { return nil }
        let rateMul = sampleRate.multipliedReportingOverflow(by: frameMul.partialValue)
        return !rateMul.overflow && rateMul.partialValue > 0 ? rateMul.partialValue : nil
    }

    private static func parseFormatChunk(from data: Data, payloadStart: Int, length: Int) -> WAVFormatSpec? {
        guard length >= 16 else { return nil }
        let audioFormat = Int(readLE(UInt16.self, from: data, at: payloadStart))
        let channels = Int(readLE(UInt16.self, from: data, at: payloadStart + 2))
        let rate = Int(readLE(UInt32.self, from: data, at: payloadStart + 4))
        let depth = Int(readLE(UInt16.self, from: data, at: payloadStart + 14))
        guard audioFormat == 1, bytesPerSecond(sampleRate: rate, channelCount: channels, bitDepth: depth) != nil
        else { return nil }
        return WAVFormatSpec(sampleRate: rate, channelCount: channels, bitDepth: depth)
    }

    private static func matchesTag(_ tag: [UInt8], in data: Data, at offset: Int) -> Bool {
        guard offset >= 0, offset + 4 <= data.count else { return false }
        let base = data.startIndex + offset
        return data[base] == tag[0] && data[base + 1] == tag[1] && data[base + 2] == tag[2] && data[base + 3] == tag[3]
    }

    private static func readLE<T: FixedWidthInteger>(_ type: T.Type, from data: Data, at offset: Int) -> T {
        let base = data.startIndex + offset
        var value: T = 0
        withUnsafeMutableBytes(of: &value) { dest in
            if let buffer = dest.baseAddress {
                _ = data.copyBytes(to: buffer.assumingMemoryBound(to: UInt8.self), from: base..<(base + MemoryLayout<T>.size))
            }
        }
        return T(littleEndian: value)
    }

    private static func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }
}
