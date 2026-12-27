#if canImport(Speech) && canImport(AVFoundation)
import AVFoundation
import Foundation
import Speech

/// On-device iOS 26 `SpeechAnalyzer` + `SpeechTranscriber` streaming session with clean fallback signaling.
enum TaskSpeechAnalyzerSession {
    /// Returns a live transcript when `SpeechTranscriber` is available and installed, or `nil` to fall back.
    static func tryCapture(
        localeIdentifier: String?,
        timeoutSeconds: TimeInterval,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String? {
        guard AVAudioApplication.shared.recordPermission == .granted else {
            throw TaskVoiceCaptureError.notAuthorized
        }
        guard SpeechTranscriber.isAvailable else { return nil }

        let requestedLocale = localeIdentifier.map(Locale.init(identifier:)) ?? .current
        guard let resolvedLocale = await SpeechTranscriber.supportedLocale(equivalentTo: requestedLocale) else {
            return nil
        }
        let installedIDs = Set(await SpeechTranscriber.installedLocales.map { $0.identifier(.bcp47) })
        guard installedIDs.contains(resolvedLocale.identifier(.bcp47)) else { return nil }

        let transcriber = SpeechTranscriber(
            locale: resolvedLocale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults],
            attributeOptions: []
        )
        guard let analyzerFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            return nil
        }
        return try await runStreamingSession(
            transcriber: transcriber,
            analyzerFormat: analyzerFormat,
            timeoutSeconds: timeoutSeconds,
            onPartialTranscript: onPartialTranscript
        )
    }

    private static func runStreamingSession(
        transcriber: SpeechTranscriber,
        analyzerFormat: AVAudioFormat,
        timeoutSeconds: TimeInterval,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

        let audioEngine = AVAudioEngine()
        let inputNode = audioEngine.inputNode
        let micFormat = inputNode.outputFormat(forBus: 0)
        guard micFormat.sampleRate > 0, micFormat.channelCount > 0,
              let converter = AVAudioConverter(from: micFormat, to: analyzerFormat) else {
            do {
                try audioSession.setActive(false, options: .notifyOthersOnDeactivation)
            } catch {
                NebliiLog.warning(
                    category: "TaskSpeechAnalyzerSession",
                    "Failed deactivating audio session: \(error.localizedDescription)"
                )
            }
            throw TaskVoiceCaptureError.captureFailed("Audio input is currently unavailable.")
        }

        let (inputSequence, inputBuilder) = AsyncStream<AnalyzerInput>.makeStream()
        let analyzer = SpeechAnalyzer(modules: [transcriber])

        inputNode.installTap(onBus: 0, bufferSize: 4096, format: micFormat) { buffer, _ in
            guard let converted = convertBuffer(buffer, using: converter, targetFormat: analyzerFormat) else { return }
            inputBuilder.yield(AnalyzerInput(buffer: converted))
        }

        defer {
            audioEngine.stop()
            inputNode.removeTap(onBus: 0)
            inputBuilder.finish()
            do {
                try audioSession.setActive(false, options: .notifyOthersOnDeactivation)
            } catch {
                NebliiLog.warning(
                    category: "TaskSpeechAnalyzerSession",
                    "Failed deactivating audio session: \(error.localizedDescription)"
                )
            }
        }

        audioEngine.prepare()
        try audioEngine.start()
        try await analyzer.start(inputSequence: inputSequence)

        let timeoutTask = Task {
            try? await Task.sleep(for: .seconds(timeoutSeconds))
            inputBuilder.finish()
            try? await analyzer.finalizeAndFinishThroughEndOfInput()
        }
        defer { timeoutTask.cancel() }

        return try await withTaskCancellationHandler {
            var committed = ""
            var volatile = ""
            for try await result in transcriber.results {
                let text = String(result.text.characters)
                if result.isFinal {
                    committed += text
                    volatile = ""
                } else {
                    volatile = text
                }
                let combined = (committed + volatile).trimmingCharacters(in: .whitespacesAndNewlines)
                if !combined.isEmpty { onPartialTranscript(combined) }
            }
            let finalText = (committed + volatile).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !finalText.isEmpty else { throw TaskVoiceCaptureError.emptyTranscript }
            return finalText
        } onCancel: {
            inputBuilder.finish()
            Task { await analyzer.cancelAndFinishNow() }
        }
    }

    private static func convertBuffer(
        _ buffer: AVAudioPCMBuffer,
        using converter: AVAudioConverter,
        targetFormat: AVAudioFormat
    ) -> AVAudioPCMBuffer? {
        let ratio = targetFormat.sampleRate / max(1.0, buffer.format.sampleRate)
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1024
        guard let output = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return nil }
        var hasProvidedInput = false
        var conversionError: NSError?
        converter.convert(to: output, error: &conversionError) { _, outStatus in
            if hasProvidedInput {
                outStatus.pointee = .noDataNow
                return nil
            }
            hasProvidedInput = true
            outStatus.pointee = .haveData
            return buffer
        }
        return conversionError == nil && output.frameLength > 0 ? output : nil
    }
}
#endif
