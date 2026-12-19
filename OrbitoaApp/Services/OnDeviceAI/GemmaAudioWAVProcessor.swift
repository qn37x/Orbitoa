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
        makeWAVData(
            fromPCM16Slice: pcmData[...],
            sampleRate: sampleRate,
            channelCount: channelCount,
            bitDepth: bitDepth
        )
    }

    /// Wraps a zero-copy PCM `Data.SubSequence` directly into a single-allocation RIFF/WAVE buffer.
    public static func makeWAVData(
        fromPCM16Slice pcmSlice: Data.SubSequence,
        sampleRate: Int = 16_000,
        channelCount: Int = 1,
        bitDepth: Int = 16
    ) -> Data {
        let safeRate = min(max(1, sampleRate), Int(UInt32.max))
        let safeChannels = min(max(1, channelCount), Int(UInt16.max))
        let safeBitDepth = min(max(8, (bitDepth / 8) * 8), Int(UInt16.max))
        let frameMul = safeChannels.multipliedReportingOverflow(by: safeBitDepth / 8)
        let bytesPerFrame = frameMul.overflow ? Int(UInt16.max) : min(frameMul.partialValue, Int(UInt16.max))
        let rateMul = safeRate.multipliedReportingOverflow(by: bytesPerFrame)
        let byteRate = rateMul.overflow ? Int(UInt32.max) : min(rateMul.partialValue, Int(UInt32.max))
        var wav = Data()
        wav.reserveCapacity(44 + pcmSlice.count)
        wav.append(contentsOf: riffSignature)
        appendLE(UInt32(min(Int(UInt32.max) - 36, max(0, pcmSlice.count)) + 36), to: &wav)
        wav.append(contentsOf: waveSignature + fmtChunkID)
        appendLE(UInt32(16), to: &wav); appendLE(UInt16(1), to: &wav)
        appendLE(UInt16(safeChannels), to: &wav); appendLE(UInt32(safeRate), to: &wav)
        appendLE(UInt32(byteRate), to: &wav); appendLE(UInt16(bytesPerFrame), to: &wav)
        appendLE(UInt16(safeBitDepth), to: &wav)
        wav.append(contentsOf: dataChunkID)
        appendLE(UInt32(min(Int(UInt32.max), max(0, pcmSlice.count))), to: &wav)
        wav.append(contentsOf: pcmSlice)
        return wav
    }

    /// Parses a RIFF/WAVE payload, skipping auxiliary metadata chunks until `fmt ` and `data` are found.
    public static func parseWAVHeader(_ wavData: Data) -> GemmaWAVInfo? {
        guard let metadata = parseWAVHeaderMetadata(wavData) else { return nil }
        return GemmaWAVInfo(
            sampleRate: metadata.format.sampleRate,
            channelCount: metadata.format.channelCount,
            bitDepth: metadata.format.bitDepth,
            pcmData: Data(wavData[metadata.dataRange])
        )
    }

    /// Computes playback duration in seconds for a valid PCM WAV payload without copying PCM bytes.
    public static func durationSeconds(forWAVData wavData: Data) -> Double {
        guard let metadata = parseWAVHeaderMetadata(wavData),
              let rate = bytesPerSecond(
                  sampleRate: metadata.format.sampleRate,
                  channelCount: metadata.format.channelCount,
                  bitDepth: metadata.format.bitDepth
              )
        else { return 0 }
        return Double(metadata.dataRange.count) / Double(rate)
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
        let estimatedCount = max(1, (totalFrames + stride - 1) / stride)
        var rawRanges: [(start: Int, count: Int)] = []
        rawRanges.reserveCapacity(estimatedCount)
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

    /// Splits a WAV recording into standalone frame-aligned chunks using zero-copy PCM slicing.
    public static func chunkWAVData(
        _ wavData: Data, maxDurationSeconds: Int = GemmaAudioFormatSpec.maxClipDurationSeconds, overlapSeconds: Double = 0.0
    ) -> [GemmaAudioClip] {
        guard let metadata = parseWAVHeaderMetadata(wavData), !metadata.dataRange.isEmpty else { return [] }
        let format = metadata.format
        let bytesPerFrame = format.channelCount * (format.bitDepth / 8)
        guard bytesPerFrame > 0,
              let bps = bytesPerSecond(
                  sampleRate: format.sampleRate, channelCount: format.channelCount, bitDepth: format.bitDepth
              )
        else { return [] }
        let totalBytes = metadata.dataRange.count
        let totalFrames = totalBytes / bytesPerFrame
        guard totalFrames > 0 else { return [] }
        let ranges = computeChunkFrameRanges(
            totalFrames: totalFrames, sampleRate: format.sampleRate,
            chunkDurationSeconds: maxDurationSeconds, overlapSeconds: overlapSeconds
        )
        let base = metadata.dataRange.lowerBound
        return ranges.map { range in
            let startByte = range.startFrame * bytesPerFrame
            let endByte = min(totalBytes, startByte + (range.frameCount * bytesPerFrame))
            let pcmSlice = wavData[(base + startByte)..<(base + endByte)]
            let chunkWAV = makeWAVData(
                fromPCM16Slice: pcmSlice,
                sampleRate: format.sampleRate,
                channelCount: format.channelCount,
                bitDepth: format.bitDepth
            )
            return GemmaAudioClip(
                wavData: chunkWAV, durationSeconds: Double(pcmSlice.count) / Double(bps), sampleRate: format.sampleRate,
                channelCount: format.channelCount, chunkIndex: range.chunkIndex, totalChunks: range.totalChunks
            )
        }
    }

    /// Streams bounded chunks from a recorded audio file on disk directly into in-memory WAV buffers.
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
        let rawChunks = try ranges.compactMap {
            try exportChunkWAVData(
                from: inputFile, readFormat: readFormat, sampleRate: sampleRate,
                channelCount: channelCount, frameRange: $0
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

    private static func parseWAVHeaderMetadata(
        _ wavData: Data
    ) -> (format: WAVFormatSpec, dataRange: Range<Data.Index>)? {
        guard wavData.count >= 12,
              matchesTag(riffSignature, in: wavData, at: 0),
              matchesTag(waveSignature, in: wavData, at: 8) else { return nil }
        var format: WAVFormatSpec?
        var dataRange: Range<Data.Index>?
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
                dataRange = start..<(start + size)
            }
            if let format, let dataRange {
                return (format, dataRange)
            }
            let paddedEnd = payloadStart + size + (size % 2)
            offset = paddedEnd <= wavData.count ? paddedEnd : (payloadStart + size)
        }
        return nil
    }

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

    private static func appendLE<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
    }

    private static func readLE<T: FixedWidthInteger>(_ type: T.Type, from data: Data, at offset: Int) -> T {
        let size = MemoryLayout<T>.size
        let base = data.startIndex + offset
        var value: T = 0
        for index in 0..<size { value |= T(data[base + index]) << (index * 8) }
        return value
    }
}

private extension GemmaAudioWAVProcessor {
    #if canImport(AVFoundation)
    static func exportChunkWAVData(
        from inputFile: AVAudioFile, readFormat: AVAudioFormat, sampleRate: Int,
        channelCount: Int, frameRange: (startFrame: Int, frameCount: Int)
    ) throws -> (wavData: Data, frameCount: Int)? {
        let startFrame = frameRange.startFrame
        let frameCount = frameRange.frameCount
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: readFormat, frameCapacity: AVAudioFrameCount(frameCount))
        else { return nil }
        inputFile.framePosition = AVAudioFramePosition(startFrame)
        try inputFile.read(into: buffer, frameCount: AVAudioFrameCount(frameCount))
        let actualFrames = Int(buffer.frameLength)
        guard actualFrames > 0 else { return nil }
        if let pcmData = encodeInterleavedPCM16(from: buffer, frameCount: actualFrames, channelCount: channelCount) {
            let wav = makeWAVData(
                fromPCM16Data: pcmData,
                sampleRate: sampleRate,
                channelCount: channelCount,
                bitDepth: GemmaAudioFormatSpec.bitDepth
            )
            return (wav, actualFrames)
        }
        return try exportChunkViaTempFile(
            buffer: buffer, readFormat: readFormat, channelCount: channelCount, actualFrames: actualFrames
        )
    }

    static func encodeInterleavedPCM16(
        from buffer: AVAudioPCMBuffer, frameCount: Int, channelCount: Int
    ) -> Data? {
        guard frameCount > 0, channelCount > 0 else { return nil }
        let sampleCount = frameCount * channelCount
        var pcm = Data(count: sampleCount * MemoryLayout<Int16>.size)
        if let floatChannels = buffer.floatChannelData {
            pcm.withUnsafeMutableBytes { rawOut in
                guard let dst = rawOut.bindMemory(to: Int16.self).baseAddress else { return }
                for frame in 0..<frameCount {
                    for channel in 0..<channelCount {
                        let clamped = max(-1.0, min(1.0, floatChannels[channel][frame]))
                        let scaled = clamped >= 1.0 ? Int16.max : Int16((clamped * 32_767.0).rounded())
                        dst[frame * channelCount + channel] = scaled.littleEndian
                    }
                }
            }
            return pcm
        }
        if let int16Channels = buffer.int16ChannelData {
            pcm.withUnsafeMutableBytes { rawOut in
                guard let dst = rawOut.bindMemory(to: Int16.self).baseAddress else { return }
                for frame in 0..<frameCount {
                    for channel in 0..<channelCount {
                        dst[frame * channelCount + channel] = int16Channels[channel][frame].littleEndian
                    }
                }
            }
            return pcm
        }
        return nil
    }

    static func exportChunkViaTempFile(
        buffer: AVAudioPCMBuffer, readFormat: AVAudioFormat, channelCount: Int, actualFrames: Int
    ) throws -> (wavData: Data, frameCount: Int) {
        let outputSettings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM), AVSampleRateKey: readFormat.sampleRate,
            AVNumberOfChannelsKey: channelCount, AVLinearPCMBitDepthKey: GemmaAudioFormatSpec.bitDepth,
            AVLinearPCMIsBigEndianKey: false, AVLinearPCMIsFloatKey: false, AVLinearPCMIsNonInterleaved: false
        ]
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
}
