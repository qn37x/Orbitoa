import Foundation

public extension AICompanionViewModel {
    /// Launches real-time voice transcription in a tracked task so view dismissal can stop cleanly.
    func beginVoiceCapture() {
        guard !isListeningVoice, voiceCaptureTask == nil else { return }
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
}

private extension AICompanionViewModel {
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
