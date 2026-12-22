import Foundation
import SwiftData

public extension AICompanionViewModel {
    /// Launches real-time voice transcription in a tracked task so view dismissal can stop cleanly.
    func beginVoiceCapture() {
        guard !isListeningVoice, voiceCaptureTask == nil else { return }
        voiceResponder.stopSpeaking()
        voiceCaptureTask = Task { [weak self] in
            guard let self else { return }
            await self.startVoiceCapture()
            if !Task.isCancelled {
                self.voiceCaptureTask = nil
            }
        }
    }

    /// Stops live voice transcription while preserving all words already transcribed into `draftText`.
    func stopVoiceCapture() {
        activeVoiceSessionID = nil
        voiceCaptureTask?.cancel()
        voiceCaptureTask = nil
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        if isListeningVoice {
            isListeningVoice = false
            let hasText = !draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            orbMood = hasText ? .happy : .idle
            OrbitoaHaptics.mediumImpact()
        }
    }

    /// Cancels any active voice capture task and resets listening indicators.
    func cancelVoiceCapture() {
        activeVoiceSessionID = nil
        voiceCaptureTask?.cancel()
        voiceCaptureTask = nil
        activeSpeechTask?.cancel()
        activeSpeechTask = nil
        if isListeningVoice {
            isListeningVoice = false
            orbMood = .idle
        }
    }

    /// Requests permission and streams spoken words in real time into `draftText`.
    func startVoiceCapture() async {
        guard !isListeningVoice else { return }
        guard !Task.isCancelled else {
            isListeningVoice = false
            return
        }

        let baseDraft = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        let voiceSessionID = UUID()
        activeVoiceSessionID = voiceSessionID
        isListeningVoice = true
        voiceErrorMessage = nil
        orbMood = .thinking
        OrbitoaHaptics.mediumImpact()

        let speechTask = makeVoiceSpeechTask(
            localeIdentifier: selectedLanguage.localeIdentifier,
            baseDraft: baseDraft,
            voiceSessionID: voiceSessionID
        )
        activeSpeechTask = speechTask
        defer {
            if activeSpeechTask == speechTask {
                activeSpeechTask = nil
            }
            if activeVoiceSessionID == voiceSessionID {
                activeVoiceSessionID = nil
            }
        }

        do {
            let transcript = try await withTaskCancellationHandler {
                try await speechTask.value
            } onCancel: {
                speechTask.cancel()
            }
            try Task.checkCancellation()
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else {
                return
            }
            applyCapturedTranscript(transcript, baseDraft: baseDraft)
        } catch {
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else {
                return
            }
            handleVoiceError(error, speechCancelled: speechTask.isCancelled)
        }
    }

    /// Starts native-audio empathetic check-in capture via `gemmaService.audioRecorder` (capped at 20 s).
    func beginEmpatheticVoiceCapture() {
        guard !isListeningEmpathy, !isThinking, empatheticStartTask == nil else { return }
        voiceResponder.stopSpeaking()
        cancelVoiceCapture()
        empatheticStartTask = Task { [weak self] in
            guard let self else { return }
            _ = await self.startEmpatheticVoiceCapture()
            if !Task.isCancelled {
                self.empatheticStartTask = nil
            }
        }
    }

    /// Requests microphone access and starts recording native WAV audio for an empathetic voice check-in.
    @discardableResult
    func startEmpatheticVoiceCapture() async -> Bool {
        guard !isListeningEmpathy, !isThinking, !Task.isCancelled else { return false }
        voiceResponder.stopSpeaking()
        cancelVoiceCapture()
        voiceErrorMessage = nil
        statusMessage = nil

        let started = await gemmaService.audioRecorder.startRecording()
        guard started else {
            isListeningEmpathy = false
            orbMood = .idle
            switch gemmaService.audioRecorder.state {
            case .permissionDenied:
                voiceErrorMessage = GemmaAudioRecorderError.permissionDenied.localizedDescription
            case .failed(let message):
                voiceErrorMessage = message
            case .idle, .recording, .finished:
                break
            }
            OrbitoaHaptics.error()
            return false
        }

        isListeningEmpathy = true
        orbMood = .thinking
        OrbitoaHaptics.mediumImpact()
        scheduleEmpatheticAutoStop()
        return true
    }

    /// Cancels an active empathetic voice capture without sending audio.
    func cancelEmpatheticVoiceCapture() {
        empatheticStartTask?.cancel()
        empatheticStartTask = nil
        empatheticAutoStopTask?.cancel()
        empatheticAutoStopTask = nil
        if isListeningEmpathy {
            isListeningEmpathy = false
            gemmaService.cancelActiveRecording()
            orbMood = .idle
        }
    }

    /// Finalizes empathetic voice capture (capped at 20 s), sends `.empatheticVoice` audio, and speaks the reply.
    func finishEmpatheticVoiceCapture(
        existingTasks: [OrbitoaTask],
        in context: ModelContext? = nil,
        referenceDate: Date = Date()
    ) async {
        _ = existingTasks
        if let startTask = empatheticStartTask {
            await startTask.value
            empatheticStartTask = nil
        }
        empatheticAutoStopTask?.cancel()
        empatheticAutoStopTask = nil

        guard isListeningEmpathy || gemmaService.audioRecorder.isRecording else { return }
        isListeningEmpathy = false

        let clips = await gemmaService.stopRecordingAndFinalizeAudio()
        guard let firstClip = clips.first else {
            voiceErrorMessage = gemmaService.mediaErrorMessage ?? GemmaAudioRecorderError.emptyRecording.localizedDescription
            orbMood = .idle
            return
        }
        let boundedClip = Self.boundedEmpatheticClip(firstClip)
        guard gemmaService.isModelReady else {
            statusMessage = "Finish private AI setup above to use voice check-ins."
            orbMood = .idle
            return
        }

        guard let (resolvedContext, fallbackContainer) = resolveEmpatheticContext(explicit: context) else {
            voiceErrorMessage = "Orbitoa couldn't save your check-in right now."
            orbMood = .idle
            return
        }
        defer { _ = fallbackContainer }

        let userLabel = AICompanionTaskPersistence.makeMultimodalUserLabel(
            trimmedText: "", imageCount: 0, audioClips: [boundedClip]
        )
        let turnGeneration = beginMultimodalTurn(userLabel: userLabel, referenceDate: referenceDate)

        do {
            let response = try await gemmaService.sendTurn(
                text: "",
                modelContext: resolvedContext,
                sharedDefaults: sharedDefaults,
                calendar: calendar,
                referenceDate: referenceDate,
                imagesOverride: [],
                audioClipsOverride: [boundedClip],
                mode: .empatheticVoice
            )
            guard sessionGeneration == turnGeneration else { return }
            applyMultimodalResponse(response, referenceDate: referenceDate)
            speakEmpatheticReplyIfEnabled(response.replyText)
        } catch {
            guard sessionGeneration == turnGeneration else { return }
            handleMultimodalError(error)
        }
    }
}

private extension AICompanionViewModel {
    func resolveEmpatheticContext(explicit: ModelContext?) -> (ModelContext, ModelContainer?)? {
        if let existing = explicit ?? attachedModelContext {
            return (existing, nil)
        }
        guard let inMemory = try? OrbitoaModelContainerFactory.makeContainer(inMemory: true) else {
            return nil
        }
        return (inMemory.mainContext, inMemory)
    }

    func speakEmpatheticReplyIfEnabled(_ replyText: String) {
        guard isSpokenReplyEnabled else { return }
        let spokenText = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !spokenText.isEmpty else { return }
        voiceResponder.speak(spokenText, localeIdentifier: selectedLanguage.localeIdentifier)
    }
    func scheduleEmpatheticAutoStop() {
        empatheticAutoStopTask?.cancel()
        let maxSeconds = GemmaPlannerEngine.maxEmpatheticAudioDurationSeconds
        empatheticAutoStopTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(maxSeconds))
            guard !Task.isCancelled, let self, self.isListeningEmpathy else { return }
            await self.finishEmpatheticVoiceCapture(existingTasks: [], in: self.attachedModelContext)
        }
    }

    static func boundedEmpatheticClip(_ clip: GemmaAudioClip) -> GemmaAudioClip {
        let limit = GemmaPlannerEngine.maxEmpatheticAudioDurationSeconds
        let maxSeconds = Double(limit)
        let measured = GemmaAudioWAVProcessor.durationSeconds(forWAVData: clip.wavData)
        guard clip.durationSeconds > maxSeconds || measured > maxSeconds else {
            return GemmaAudioClip(
                wavData: clip.wavData, durationSeconds: clip.durationSeconds,
                sampleRate: clip.sampleRate, channelCount: clip.channelCount, chunkIndex: 0, totalChunks: 1
            )
        }
        if let trimmed = GemmaAudioWAVProcessor.chunkWAVData(
            clip.wavData, maxDurationSeconds: limit, overlapSeconds: 0.0
        ).first {
            return GemmaAudioClip(
                wavData: trimmed.wavData, durationSeconds: min(trimmed.durationSeconds, maxSeconds),
                sampleRate: trimmed.sampleRate, channelCount: trimmed.channelCount, chunkIndex: 0, totalChunks: 1
            )
        }
        return GemmaAudioClip(
            wavData: clip.wavData, durationSeconds: maxSeconds,
            sampleRate: clip.sampleRate, channelCount: clip.channelCount, chunkIndex: 0, totalChunks: 1
        )
    }

    func makeVoiceSpeechTask(
        localeIdentifier: String,
        baseDraft: String,
        voiceSessionID: UUID
    ) -> Task<String, Error> {
        let onPartial: @Sendable (String) -> Void = { [weak self] partial in
            let target = self
            Task { @MainActor in
                guard let target,
                      target.isListeningVoice,
                      target.activeVoiceSessionID == voiceSessionID else {
                    return
                }
                target.applyLivePartialTranscript(partial, baseDraft: baseDraft)
            }
        }
        return Task<String, Error> { [voiceClient] in
            let authorized = await voiceClient.requestAuthorization()
            try Task.checkCancellation()
            guard authorized else {
                throw TaskVoiceCaptureError.notAuthorized
            }
            return try await voiceClient.streamLiveTranscript(
                localeIdentifier: localeIdentifier,
                onPartialTranscript: onPartial
            )
        }
    }

    func applyLivePartialTranscript(_ transcript: String, baseDraft: String) {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        draftText = baseDraft.isEmpty ? trimmed : "\(baseDraft), \(trimmed)"
    }

    func applyCapturedTranscript(_ transcript: String, baseDraft: String) {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        isListeningVoice = false
        guard !trimmed.isEmpty else {
            voiceErrorMessage = TaskVoiceCaptureError.emptyTranscript.localizedDescription
            orbMood = .idle
            return
        }

        draftText = baseDraft.isEmpty ? trimmed : "\(baseDraft), \(trimmed)"
        orbMood = .happy
    }

    func handleVoiceError(_ error: Error, speechCancelled: Bool) {
        isListeningVoice = false
        if error is CancellationError || Task.isCancelled || speechCancelled {
            orbMood = .idle
            return
        }
        voiceErrorMessage = error.localizedDescription
        orbMood = .idle
    }
}
