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
            LiviiHaptics.mediumImpact()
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

    /// Requests permission and streams spoken words in real time into `draftText` via native iOS STT.
    func startVoiceCapture() async {
        guard !isListeningVoice else { return }
        guard !Task.isCancelled else {
            isListeningVoice = false
            return
        }

        let initialPrefix = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        voiceBasePrefix = initialPrefix
        voiceUsedInitialCommaSeparator = !initialPrefix.isEmpty
        voiceConsumedPrefix = ""
        lastVoiceFullTranscript = ""
        lastAppliedVoiceDraft = draftText

        let voiceSessionID = UUID()
        activeVoiceSessionID = voiceSessionID
        isListeningVoice = true
        voiceErrorMessage = nil
        orbMood = .thinking
        LiviiHaptics.mediumImpact()

        let speechTask = makeVoiceSpeechTask(
            localeIdentifier: selectedLanguage.localeIdentifier,
            voiceSessionID: voiceSessionID
        )
        activeSpeechTask = speechTask
        defer {
            if activeSpeechTask == speechTask { activeSpeechTask = nil }
            if activeVoiceSessionID == voiceSessionID { activeVoiceSessionID = nil }
        }

        do {
            let transcript = try await withTaskCancellationHandler {
                try await speechTask.value
            } onCancel: {
                speechTask.cancel()
            }
            try Task.checkCancellation()
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else { return }
            applyCapturedTranscript(transcript)
        } catch {
            guard activeSpeechTask == nil || activeSpeechTask == speechTask else { return }
            handleVoiceError(error, speechCancelled: speechTask.isCancelled)
        }
    }

    /// Starts native iOS STT capture for an empathetic voice check-in (zero raw WAV sent to LLM).
    func beginEmpatheticVoiceCapture() {
        guard !isListeningEmpathy, !isThinking else { return }
        voiceResponder.stopSpeaking()
        cancelVoiceCapture()
        Task { [weak self] in
            _ = await self?.startEmpatheticVoiceCapture()
        }
    }

    /// Requests speech/microphone authorization and begins streaming STT for an empathetic check-in.
    @discardableResult
    func startEmpatheticVoiceCapture() async -> Bool {
        guard !isListeningEmpathy, !isThinking, !Task.isCancelled else { return false }
        voiceResponder.stopSpeaking()
        cancelVoiceCapture()
        voiceErrorMessage = nil
        statusMessage = nil
        empatheticTranscriptBuffer = ""

        let authorized = await voiceClient.requestAuthorization()
        guard authorized else {
            isListeningEmpathy = false
            orbMood = .idle
            voiceErrorMessage = TaskVoiceCaptureError.notAuthorized.localizedDescription
            LiviiHaptics.error()
            return false
        }

        isListeningEmpathy = true
        orbMood = .thinking
        LiviiHaptics.mediumImpact()
        let localeID = selectedLanguage.localeIdentifier
        let onPartial: @Sendable (String) -> Void = { [weak self] partial in
            let target = self
            Task { @MainActor in
                guard let target, target.isListeningEmpathy else { return }
                let trimmed = partial.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    target.empatheticTranscriptBuffer = trimmed
                }
            }
        }
        empatheticVoiceTask = Task<String, Error> { [voiceClient] in
            try await voiceClient.streamLiveTranscript(
                localeIdentifier: localeID,
                onPartialTranscript: onPartial
            )
        }
        return true
    }

    /// Cancels an active empathetic voice check-in without sending a turn.
    func cancelEmpatheticVoiceCapture() {
        empatheticVoiceTask?.cancel()
        empatheticVoiceTask = nil
        empatheticTranscriptBuffer = ""
        if isListeningEmpathy {
            isListeningEmpathy = false
            orbMood = .idle
        }
    }

    /// Enqueues empathetic voice completion on the ViewModel so tab switches never cancel inference.
    func enqueueEmpatheticVoiceCompletion(
        existingTasks: [LiviiTask],
        in context: ModelContext? = nil,
        referenceDate: Date = Date()
    ) {
        let resolvedContext = attachedModelContext ?? context
        activeTurnTask?.cancel()
        activeTurnTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.runProtectedInference {
                await self.finishEmpatheticVoiceCapture(
                    existingTasks: existingTasks,
                    in: resolvedContext,
                    referenceDate: referenceDate
                )
            }
            self.activeTurnTask = nil
        }
    }

    /// Finalizes native STT capture, sends the transcribed text in `.empatheticVoice` mode, and speaks the reply.
    func finishEmpatheticVoiceCapture(
        existingTasks: [LiviiTask],
        in context: ModelContext? = nil,
        referenceDate: Date = Date()
    ) async {
        _ = existingTasks
        guard isListeningEmpathy || empatheticVoiceTask != nil else { return }
        isListeningEmpathy = false

        var transcript = empatheticTranscriptBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if let activeTask = empatheticVoiceTask {
            activeTask.cancel()
            if transcript.isEmpty, let resolved = try? await activeTask.value {
                transcript = resolved.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            empatheticVoiceTask = nil
        }
        empatheticTranscriptBuffer = ""

        guard !transcript.isEmpty else {
            voiceErrorMessage = TaskVoiceCaptureError.emptyTranscript.localizedDescription
            orbMood = .idle
            return
        }
        guard allowsRealTurnOrPresentPaywall() else {
            orbMood = .idle
            return
        }
        guard companionService.isModelReady else {
            statusMessage = "Finish private AI setup above to use voice check-ins."
            orbMood = .idle
            return
        }

        guard let (resolvedContext, fallbackContainer) = resolveEmpatheticContext(explicit: context) else {
            voiceErrorMessage = "Livii couldn't save your check-in right now."
            orbMood = .idle
            return
        }
        defer { _ = fallbackContainer }

        let turnGeneration = beginMultimodalTurn(userLabel: transcript, referenceDate: referenceDate)

        do {
            let response = try await companionService.sendTurn(
                text: transcript,
                modelContext: resolvedContext,
                sharedDefaults: sharedDefaults,
                calendar: calendar,
                referenceDate: referenceDate,
                imagesOverride: [],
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
        guard let inMemory = try? LiviiModelContainerFactory.makeContainer(inMemory: true) else {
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

    func makeVoiceSpeechTask(
        localeIdentifier: String,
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
                target.applyLivePartialTranscript(partial)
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

    func mergeIncomingVoiceTranscript(_ transcript: String) -> String? {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if draftText != lastAppliedVoiceDraft {
            voiceBasePrefix = draftText
            voiceUsedInitialCommaSeparator = false
            voiceConsumedPrefix = lastVoiceFullTranscript
        }

        let activeSpoken = extractDeltaSpeech(from: trimmed, consumedPrefix: voiceConsumedPrefix)
        lastVoiceFullTranscript = trimmed
        guard !activeSpoken.isEmpty else {
            lastAppliedVoiceDraft = draftText
            return draftText
        }

        let combined: String
        if voiceBasePrefix.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            combined = activeSpoken
        } else if voiceUsedInitialCommaSeparator {
            combined = "\(voiceBasePrefix), \(activeSpoken)"
        } else if voiceBasePrefix.hasSuffix(" ") || voiceBasePrefix.hasSuffix("\n") {
            combined = "\(voiceBasePrefix)\(activeSpoken)"
        } else {
            combined = "\(voiceBasePrefix) \(activeSpoken)"
        }
        draftText = combined
        lastAppliedVoiceDraft = combined
        return combined
    }

    func extractDeltaSpeech(from incoming: String, consumedPrefix: String) -> String {
        guard !consumedPrefix.isEmpty else { return incoming }
        let lowerIncoming = incoming.lowercased()
        let lowerConsumed = consumedPrefix.lowercased()
        if lowerIncoming.hasPrefix(lowerConsumed) {
            let start = incoming.index(incoming.startIndex, offsetBy: consumedPrefix.count)
            return String(incoming[start...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if lowerConsumed.hasPrefix(lowerIncoming) {
            return ""
        }
        return incoming
    }

    func applyLivePartialTranscript(_ transcript: String) {
        _ = mergeIncomingVoiceTranscript(transcript)
    }

    func applyCapturedTranscript(_ transcript: String) {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        isListeningVoice = false
        guard !trimmed.isEmpty else {
            voiceErrorMessage = TaskVoiceCaptureError.emptyTranscript.localizedDescription
            orbMood = .idle
            return
        }

        _ = mergeIncomingVoiceTranscript(trimmed)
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
