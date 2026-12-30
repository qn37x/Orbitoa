import AVFoundation
import Foundation

/// Abstraction for ambient soundscape playback during focus sessions.
public protocol FocusSoundscapePlaying: Sendable {
    func start(soundscape: SoundscapeKind)
    func stop()
}

/// Chord frequencies for procedural Lo-Fi synthesis.
private struct FocusLofiChord: Sendable {
    let root: Double
    let third: Double
    let seventh: Double
}

/// Lock-free, allocation-free procedural audio synthesizer owned exclusively by one render callback.
final class FocusSoundscapeSynthState: @unchecked Sendable {
    private let soundscape: SoundscapeKind
    private let sampleRate: Double
    private var rngState: UInt64 = 0x9E37_79B9_7F4A_7C15
    private var brownAccum: Float = 0
    private var pinkLow: Float = 0
    private var lfoPhaseA: Double = 0
    private var lfoPhaseB: Double = 0
    private var tonePhaseA: Double = 0
    private var tonePhaseB: Double = 0
    private var tonePhaseC: Double = 0
    private var dropPhase: Double = 0
    private var dropEnvelope: Float = 0
    private var dropFreq: Double = 1_100
    private var noteSampleCounter: Int = 0
    private var noteEnvelope: Float = 0
    private var noteIndex: Int = 0

    init(soundscape: SoundscapeKind, sampleRate: Double) {
        self.soundscape = soundscape
        self.sampleRate = max(8_000, sampleRate)
    }

    func render(frameCount: Int, bufferList: UnsafeMutablePointer<AudioBufferList>) {
        let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
        for frame in 0..<frameCount {
            let sample = nextSample()
            for index in 0..<buffers.count {
                guard let data = buffers[index].mData else {
                    continue
                }
                let channels = max(1, Int(buffers[index].mNumberChannels))
                let samples = data.assumingMemoryBound(to: Float.self)
                for channel in 0..<channels {
                    samples[frame * channels + channel] = sample
                }
            }
        }
    }

    func nextSample() -> Float {
        switch soundscape {
        case .silence:
            return 0
        case .brownNoise:
            return nextBrownNoiseSample()
        case .rainOnWindow:
            return nextRainSample()
        case .forestBreeze:
            return nextForestBreezeSample()
        case .lofiBeats:
            return nextLofiSample()
        case .softPiano:
            return nextSoftPianoSample()
        }
    }

    private func nextBrownNoiseSample() -> Float {
        let white = nextWhiteNoise()
        brownAccum = (brownAccum + (0.02 * white)) / 1.02
        let breath = Float(0.85 + 0.15 * sin(advancePhase(&lfoPhaseA, frequency: 0.08)))
        return clampSample(brownAccum * 1.4 * breath)
    }

    private func nextRainSample() -> Float {
        let white = nextWhiteNoise()
        pinkLow = (pinkLow * 0.92) + (white * 0.08)
        let hiss = (white - pinkLow) * 0.14 + pinkLow * 0.28
        if dropEnvelope < 0.001, (rngState & 0x3FFF) == 1 {
            dropEnvelope = 0.12
            dropFreq = 850.0 + Double(rngState % 500)
        }
        let drop = Float(sin(advancePhase(&dropPhase, frequency: dropFreq))) * dropEnvelope
        dropEnvelope *= 0.9985
        return clampSample(hiss + drop)
    }

    private func nextForestBreezeSample() -> Float {
        let white = nextWhiteNoise()
        brownAccum = (brownAccum * 0.96) + (white * 0.04)
        let gustA = 0.55 + 0.45 * sin(advancePhase(&lfoPhaseA, frequency: 0.07))
        let gustB = 0.55 + 0.45 * sin(advancePhase(&lfoPhaseB, frequency: 0.11))
        let shimmer = Float(sin(advancePhase(&tonePhaseA, frequency: 220.0))) * 0.015 * Float(gustB)
        return clampSample((brownAccum * 0.7 * Float(gustA)) + shimmer)
    }

    private func nextLofiSample() -> Float {
        let chordStepSamples = Int(sampleRate * 2.4)
        noteSampleCounter += 1
        if noteSampleCounter >= chordStepSamples {
            noteSampleCounter = 0
            noteIndex = (noteIndex + 1) % 4
        }
        let freqs = lofiChordFrequencies(for: noteIndex)
        let toneA = sin(advancePhase(&tonePhaseA, frequency: freqs.root))
        let toneB = sin(advancePhase(&tonePhaseB, frequency: freqs.third)) * 0.7
        let toneC = sin(advancePhase(&tonePhaseC, frequency: freqs.seventh)) * 0.55
        let progress = Double(noteSampleCounter) / Double(max(1, chordStepSamples))
        let envelope = Float(sin(min(1.0, progress) * Double.pi))
        let vinyl = nextWhiteNoise() * 0.012
        let warmPad = Float(toneA + toneB + toneC) * 0.075 * envelope
        return clampSample(warmPad + vinyl)
    }

    private func nextSoftPianoSample() -> Float {
        let noteStepSamples = Int(sampleRate * 1.35)
        if noteSampleCounter == 0 {
            noteEnvelope = 0.24
            noteIndex = (noteIndex + 1) % 5
        }
        noteSampleCounter = (noteSampleCounter + 1) % max(1, noteStepSamples)
        let freq = softPianoFrequency(for: noteIndex)
        let fundamental = sin(advancePhase(&tonePhaseA, frequency: freq))
        let harmonic = sin(advancePhase(&tonePhaseB, frequency: freq * 2.0)) * 0.28
        let sample = Float(fundamental + harmonic) * noteEnvelope
        noteEnvelope *= 0.99992
        return clampSample(sample)
    }

    private func nextWhiteNoise() -> Float {
        rngState ^= rngState << 13
        rngState ^= rngState >> 7
        rngState ^= rngState << 17
        let normalized = Float(rngState & 0xFFFF) / 32_768.0
        return normalized - 1.0
    }

    private func advancePhase(_ phase: inout Double, frequency: Double) -> Double {
        phase += (2.0 * Double.pi * frequency) / sampleRate
        if phase >= 2.0 * Double.pi {
            phase.formTruncatingRemainder(dividingBy: 2.0 * Double.pi)
        }
        return phase
    }

    private func lofiChordFrequencies(for index: Int) -> FocusLofiChord {
        switch index {
        case 0:
            return FocusLofiChord(root: 174.61, third: 220.00, seventh: 329.63)
        case 1:
            return FocusLofiChord(root: 164.81, third: 196.00, seventh: 293.66)
        case 2:
            return FocusLofiChord(root: 146.83, third: 174.61, seventh: 261.63)
        default:
            return FocusLofiChord(root: 130.81, third: 164.81, seventh: 246.94)
        }
    }

    private func softPianoFrequency(for index: Int) -> Double {
        switch index {
        case 0:
            return 261.63
        case 1:
            return 329.63
        case 2:
            return 392.00
        case 3:
            return 493.88
        default:
            return 587.33
        }
    }

    private func clampSample(_ value: Float) -> Float {
        min(0.35, max(-0.35, value))
    }
}

private final class FocusSoundscapePipeline: @unchecked Sendable {
    let engine: AVAudioEngine
    let sourceNode: AVAudioSourceNode

    init(engine: AVAudioEngine, sourceNode: AVAudioSourceNode) {
        self.engine = engine
        self.sourceNode = sourceNode
    }

    func teardown() {
        engine.stop()
        engine.reset()
    }
}

/// Thread-safe soundscape playback controller synthesizing gentle procedural ambient audio via AVFoundation.
public final class FocusSoundscapeService: FocusSoundscapePlaying, @unchecked Sendable {
    private let lock = NSLock()
    private let audioQueue = DispatchQueue(label: "com.livii.focus.soundscape", qos: .userInitiated)
    private var requestGeneration: UInt64 = 0
    private var storedSoundscape: SoundscapeKind = .silence
    private var storedIsPlaying = false
    private var activePipeline: FocusSoundscapePipeline?

    public init() {}

    deinit {
        let pipeline = lock.withLock {
            let current = activePipeline
            activePipeline = nil
            storedIsPlaying = false
            requestGeneration &+= 1
            return current
        }
        if let pipeline {
            audioQueue.async {
                pipeline.teardown()
            }
        }
    }

    /// Most recently selected soundscape track.
    public var activeSoundscape: SoundscapeKind {
        lock.withLock { storedSoundscape }
    }

    /// Indicates whether non-silent ambient playback is currently active.
    public var isPlaying: Bool {
        lock.withLock { storedIsPlaying }
    }

    /// Starts or switches ambient playback for `soundscape`, silencing automatically for `.silence`.
    public func start(soundscape: SoundscapeKind) {
        let (previousPipeline, generation): (FocusSoundscapePipeline?, UInt64) = lock.withLock {
            let current = activePipeline
            activePipeline = nil
            storedSoundscape = soundscape
            storedIsPlaying = soundscape != .silence
            requestGeneration &+= 1
            return (current, requestGeneration)
        }

        audioQueue.async { [weak self] in
            previousPipeline?.teardown()
            guard soundscape != .silence, let self else {
                return
            }
            let isStillCurrent = self.lock.withLock {
                self.requestGeneration == generation && self.storedIsPlaying
            }
            guard isStillCurrent, let newPipeline = Self.makeAndStartPipeline(for: soundscape) else {
                return
            }
            let shouldKeep = self.lock.withLock {
                guard
                    self.requestGeneration == generation,
                    self.storedIsPlaying,
                    self.storedSoundscape == soundscape,
                    self.activePipeline == nil
                else {
                    return false
                }
                self.activePipeline = newPipeline
                return true
            }
            if !shouldKeep {
                newPipeline.teardown()
            }
        }
    }

    /// Pauses or stops active ambient playback while preserving the selected track metadata.
    public func stop() {
        let previousPipeline: FocusSoundscapePipeline? = lock.withLock {
            let current = activePipeline
            activePipeline = nil
            storedIsPlaying = false
            requestGeneration &+= 1
            return current
        }
        if let previousPipeline {
            audioQueue.async {
                previousPipeline.teardown()
            }
        }
    }

    nonisolated private static func configureAudioSession() {
        #if os(iOS)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Audio session activation can fail in headless CI Simulators; ignore gracefully.
        }
        #endif
    }

    nonisolated private static func makeAndStartPipeline(for soundscape: SoundscapeKind) -> FocusSoundscapePipeline? {
        configureAudioSession()

        let engine = AVAudioEngine()
        let mixerFormat = engine.mainMixerNode.outputFormat(forBus: 0)
        let outputFormat = engine.outputNode.outputFormat(forBus: 0)
        guard
            mixerFormat.sampleRate > 0,
            mixerFormat.channelCount > 0,
            outputFormat.sampleRate > 0,
            outputFormat.channelCount > 0
        else {
            return nil
        }

        guard let format = AVAudioFormat(
            standardFormatWithSampleRate: mixerFormat.sampleRate,
            channels: mixerFormat.channelCount
        ) else {
            return nil
        }

        let synth = FocusSoundscapeSynthState(soundscape: soundscape, sampleRate: format.sampleRate)
        let renderBlock: @Sendable (
            UnsafeMutablePointer<ObjCBool>,
            UnsafePointer<AudioTimeStamp>,
            AVAudioFrameCount,
            UnsafeMutablePointer<AudioBufferList>
        ) -> OSStatus = { _, _, frameCount, audioBufferList in
            synth.render(frameCount: Int(frameCount), bufferList: audioBufferList)
            return noErr
        }

        let sourceNode = AVAudioSourceNode(format: format, renderBlock: renderBlock)
        engine.attach(sourceNode)
        engine.connect(sourceNode, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 0.35

        do {
            try engine.start()
            return FocusSoundscapePipeline(engine: engine, sourceNode: sourceNode)
        } catch {
            engine.stop()
            engine.reset()
            return nil
        }
    }
}
