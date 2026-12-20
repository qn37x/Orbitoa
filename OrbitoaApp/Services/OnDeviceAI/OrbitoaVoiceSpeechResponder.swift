#if canImport(AVFoundation)
import AVFoundation
#endif
import Foundation
import Observation

/// Abstraction for speaking Orbitoa's empathetic voice replies aloud on-device.
@MainActor
public protocol OrbitoaVoiceSpeechResponding: Sendable {
    var isSpeaking: Bool { get }
    func speak(_ text: String, localeIdentifier: String)
    func stopSpeaking()
}

/// On-device `AVSpeechSynthesizer` responder selecting enhanced/premium voices and managing `AVAudioSession`.
@Observable
@MainActor
public final class OrbitoaVoiceSpeechResponder: NSObject, OrbitoaVoiceSpeechResponding {
    public private(set) var isSpeaking = false

    #if canImport(AVFoundation)
    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    #endif

    override public init() {
        super.init()
        #if canImport(AVFoundation)
        synthesizer.delegate = self
        #endif
    }

    public func speak(_ text: String, localeIdentifier: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { stopSpeaking(); return }
        #if canImport(AVFoundation)
        if synthesizer.isSpeaking || synthesizer.isPaused { synthesizer.stopSpeaking(at: .immediate) }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
        try? session.setActive(true)

        let utterance = AVSpeechUtterance(string: trimmed)
        utterance.voice = Self.selectBestVoice(for: localeIdentifier)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        isSpeaking = true
        synthesizer.speak(utterance)
        #else
        isSpeaking = false
        #endif
    }

    public func stopSpeaking() {
        #if canImport(AVFoundation)
        if synthesizer.isSpeaking || synthesizer.isPaused { synthesizer.stopSpeaking(at: .immediate) }
        #endif
        deactivatePlaybackSession()
    }

    private func deactivatePlaybackSession() {
        isSpeaking = false
        #if canImport(AVFoundation)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }

    #if canImport(AVFoundation)
    private static func selectBestVoice(for localeIdentifier: String) -> AVSpeechSynthesisVoice? {
        let normalized = localeIdentifier.replacingOccurrences(of: "_", with: "-").lowercased()
        let langPrefix = normalized.split(separator: "-").first.map(String.init) ?? normalized
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter { voice in
            let code = voice.language.lowercased()
            return code == normalized || code.hasPrefix("\(langPrefix)-") || code == langPrefix
        }
        let ranked = candidates.max { lhs, rhs in
            voiceRank(lhs, targetLocale: normalized) < voiceRank(rhs, targetLocale: normalized)
        }
        return ranked ?? AVSpeechSynthesisVoice(language: localeIdentifier)
    }

    private static func voiceRank(_ voice: AVSpeechSynthesisVoice, targetLocale: String) -> Int {
        let qualityScore: Int
        switch voice.quality {
        case .premium: qualityScore = 30
        case .enhanced: qualityScore = 20
        default: qualityScore = 10
        }
        let exactBonus = voice.language.lowercased() == targetLocale ? 5 : 0
        return qualityScore + exactBonus
    }
    #endif
}

#if canImport(AVFoundation)
extension OrbitoaVoiceSpeechResponder: AVSpeechSynthesizerDelegate {
    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.deactivatePlaybackSession() }
    }

    public nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.deactivatePlaybackSession() }
    }
}
#endif

/// Deterministic mock speech responder for unit tests and SwiftUI previews.
@Observable
@MainActor
public final class MockOrbitoaVoiceSpeechResponder: OrbitoaVoiceSpeechResponding {
    public private(set) var isSpeaking = false
    public private(set) var spokenUtterances: [(text: String, localeIdentifier: String)] = []
    public private(set) var stopCallCount = 0

    public init() {}

    public func speak(_ text: String, localeIdentifier: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { stopSpeaking(); return }
        spokenUtterances.append((text: trimmed, localeIdentifier: localeIdentifier))
        isSpeaking = true
    }

    public func stopSpeaking() {
        stopCallCount += 1
        isSpeaking = false
    }

    public func finishSpeaking() {
        isSpeaking = false
    }
}
