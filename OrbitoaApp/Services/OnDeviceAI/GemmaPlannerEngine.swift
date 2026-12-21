import Foundation

/// Off-main-actor inference orchestrator managing model validation, fallback, tool binding, and RAM guards.
public actor GemmaPlannerEngine {
    public static let maxEmpatheticAudioDurationSeconds: Int = 20

    public let deviceCapabilities: GemmaDeviceCapabilities
    public private(set) var isSessionLoaded = false
    public private(set) var didFallbackToCPUVision = false
    public private(set) var didFallbackToCPUBackend = false
    public private(set) var memoryWarningCount = 0

    private let runtime: (any GemmaInferenceRuntime)?
    private let taskToolRegistry: GemmaTaskToolRegistry
    private let systemPrompt: String
    private let memoryObserver: MemoryWarningObserverBox?
    private let minimumModelBytes: Int64
    private let cacheDirectoryOverride: String?
    private var loadedModelPath: String?
    private var activeConfiguration: GemmaRuntimeConfiguration?
    private var activeInteractionMode: GemmaInteractionMode = .quickTask
    private var interruptedDuringActiveTurn = false
    private var memoryWindow = GemmaConversationMemoryWindow()

    public init(
        runtime: (any GemmaInferenceRuntime)? = nil, capabilities: GemmaDeviceCapabilities = .current,
        taskToolRegistry: GemmaTaskToolRegistry = .shared, observeMemoryWarnings: Bool = true,
        minimumModelBytes: Int64 = GemmaModelFileValidator.defaultMinimumValidBytes, cacheDirectoryOverride: String? = nil
    ) {
        if let runtime {
            self.runtime = runtime
        } else {
            #if canImport(LiteRTLM)
            self.runtime = LiveLiteRTLMRuntime()
            #else
            self.runtime = nil
            #endif
        }
        self.deviceCapabilities = capabilities
        self.taskToolRegistry = taskToolRegistry
        self.systemPrompt = GemmaPlannerPromptBuilder.systemPrompt
        self.memoryObserver = observeMemoryWarnings ? MemoryWarningObserverBox() : nil
        self.minimumModelBytes = minimumModelBytes
        self.cacheDirectoryOverride = cacheDirectoryOverride
        memoryObserver?.startObserving { [weak self] in Task { await self?.handleMemoryWarning() } }
    }

    deinit { memoryObserver?.invalidate() }

    /// Initializes the inference engine for `modelURL`, falling back to CPU vision and full CPU on failure.
    public func prepare(modelURL: URL) async throws {
        try Task.checkCancellation()
        let canonicalPath = try GemmaModelFileValidator.validatedCanonicalPath(for: modelURL, minimumBytes: minimumModelBytes)
        guard let runtime else { throw GemmaPlannerEngineError.runtimeUnavailable }
        if isSessionLoaded && loadedModelPath == canonicalPath { return }
        if isSessionLoaded { await releaseSession() }

        var lastError: Error?
        for configuration in candidateConfigurations(for: canonicalPath) {
            try Task.checkCancellation()
            do {
                try await runtime.initialize(configuration: configuration, systemPrompt: systemPrompt)
                markLoaded(path: canonicalPath, configuration: configuration)
                return
            } catch is CancellationError {
                clearLoadedState()
                throw CancellationError()
            } catch {
                OrbitoaEngineDiagnostics.logEngineFailure(stage: "prepare", configuration: configuration, error: error)
                lastError = error
            }
        }
        clearLoadedState()
        throw GemmaPlannerEngineError.initializationFailed(lastError?.localizedDescription ?? "Initialization failed")
    }

    /// Backwards-compatible entry point mapping `enableThinking` to `.strategicPlan` or `.quickTask`.
    public func send(
        _ request: GemmaMultimodalRequest, modelURL: URL,
        taskStore: any GemmaTaskStoreServing, enableThinking: Bool
    ) async throws -> GemmaInferenceResponse {
        try await send(request, modelURL: modelURL, taskStore: taskStore, mode: enableThinking ? .strategicPlan : .quickTask)
    }

    /// Sends a multimodal request through `runtime` using the prompt, thinking budget, and guardrails for `mode`.
    public func send(
        _ request: GemmaMultimodalRequest, modelURL: URL,
        taskStore: any GemmaTaskStoreServing, mode: GemmaInteractionMode = .quickTask
    ) async throws -> GemmaInferenceResponse {
        try Task.checkCancellation()
        let rawValidClips = request.audioClips.filter { !$0.wavData.isEmpty }
        let validAudioClips = mode == .empatheticVoice
            ? Self.boundedEmpatheticAudioClips(from: rawValidClips)
            : rawValidClips
        let effectiveRequest = Self.normalizedRequest(request, mode: mode, validAudioClips: validAudioClips)
        let parts = effectiveRequest.orderedParts()
        guard !parts.isEmpty else { throw GemmaPlannerEngineError.emptyRequest }

        let canonicalPath = try GemmaModelFileValidator.validatedCanonicalPath(for: modelURL, minimumBytes: minimumModelBytes)
        if !isSessionLoaded || loadedModelPath != canonicalPath { try await prepare(modelURL: modelURL) }
        guard let runtime else { throw GemmaPlannerEngineError.runtimeUnavailable }

        var effectiveThinking = mode == .empatheticVoice ? false : mode.enablesThinking
        let basePrompt = Self.basePrompt(for: mode, defaultSystemPrompt: systemPrompt)
        let contextualPrompt = memoryWindow.augmentedSystemPrompt(basePrompt: basePrompt)
        try await reconfigureIfNeeded(
            runtime: runtime, mode: mode, contextualPrompt: contextualPrompt, effectiveThinking: &effectiveThinking
        )

        interruptedDuringActiveTurn = false
        let baselineCreated = await taskStore.recordedCreatedTasks().count
        let baselinePlans = await taskStore.recordedProposedPlans().count
        let sendContext = SendContext(
            request: effectiveRequest, parts: parts, validAudioClips: validAudioClips,
            canonicalPath: canonicalPath, runtime: runtime, taskStore: taskStore,
            contextualPrompt: contextualPrompt,
            baselineCreated: baselineCreated, baselinePlans: baselinePlans
        )
        let recordedUserText = Self.memoryUserText(for: request, mode: mode)
        let rawReplyText: String
        do {
            rawReplyText = try await executeSendWithRecovery(
                context: sendContext, effectiveThinking: &effectiveThinking
            )
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if let recovered = await recoverAfterPostToolError(
                error: error, sendContext: sendContext,
                effectiveThinking: effectiveThinking, recordedUserText: recordedUserText
            ) {
                return recovered
            }
            OrbitoaEngineDiagnostics.logEngineFailure(stage: "send", configuration: activeConfiguration, error: error)
            if let engineError = error as? GemmaPlannerEngineError { throw engineError }
            let memHit = interruptedDuringActiveTurn
            await releaseSession()
            throw GemmaInferenceFailureClassifier.classify(error, wasInterruptedByMemoryWarning: memHit)
        }

        let newlyCreated = Array((await taskStore.recordedCreatedTasks()).dropFirst(baselineCreated))
        let newPlans = Array((await taskStore.recordedProposedPlans()).dropFirst(baselinePlans))
        try GemmaInferenceFailureClassifier.validateVisibleReply(
            rawReplyText, createdCount: newlyCreated.count, plansCount: newPlans.count
        )
        let response = makeResponse(
            rawReply: rawReplyText, newlyCreated: newlyCreated, newPlans: newPlans, usedThinking: effectiveThinking
        )
        memoryWindow.recordTurn(userText: recordedUserText, assistantReply: response.replyText)
        return response
    }

    /// Resets conversation history while keeping the underlying loaded model ready.
    public func resetConversation() async throws {
        guard let runtime, isSessionLoaded else { throw GemmaPlannerEngineError.runtimeUnavailable }
        memoryWindow.clear()
        do {
            try await runtime.resetConversation(systemPrompt: systemPrompt)
            activeInteractionMode = .quickTask
        } catch let engineError as GemmaPlannerEngineError {
            OrbitoaEngineDiagnostics.logEngineFailure(
                stage: "resetConversation", configuration: activeConfiguration, error: engineError
            )
            await releaseSession()
            throw engineError
        } catch {
            OrbitoaEngineDiagnostics.logEngineFailure(
                stage: "resetConversation", configuration: activeConfiguration, error: error
            )
            let memHit = interruptedDuringActiveTurn
            await releaseSession()
            throw GemmaInferenceFailureClassifier.classify(error, wasInterruptedByMemoryWarning: memHit, isSessionReset: true)
        }
    }

    /// Releases native runtime handles so memory can be reclaimed cleanly.
    public func releaseSession() async {
        await runtime?.close()
        memoryWindow.clear()
        isSessionLoaded = false
        loadedModelPath = nil
        activeConfiguration = nil
        activeInteractionMode = .quickTask
    }

    /// Responds to iOS low-memory warnings by incrementing count and releasing the runtime session.
    public func handleMemoryWarning() async {
        memoryWarningCount += 1
        interruptedDuringActiveTurn = true
        await releaseSession()
    }
}

private extension GemmaPlannerEngine {
    struct SendContext {
        let request: GemmaMultimodalRequest
        let parts: [GemmaMessagePart]
        let validAudioClips: [GemmaAudioClip]
        let canonicalPath: String
        let runtime: any GemmaInferenceRuntime
        let taskStore: any GemmaTaskStoreServing
        let contextualPrompt: String
        let baselineCreated: Int
        let baselinePlans: Int
    }

    static func basePrompt(for mode: GemmaInteractionMode, defaultSystemPrompt: String) -> String {
        switch mode {
        case .quickTask: return defaultSystemPrompt
        case .strategicPlan: return GemmaPlannerPromptBuilder.strategicThinkingPrompt
        case .empatheticVoice: return GemmaPlannerPromptBuilder.empatheticVoicePrompt
        }
    }

    static func memoryUserText(for request: GemmaMultimodalRequest, mode: GemmaInteractionMode) -> String {
        let trimmed = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        return (mode == .empatheticVoice && trimmed.isEmpty) ? "[Nota de voz emocional]" : request.text
    }

    static func normalizedRequest(
        _ request: GemmaMultimodalRequest, mode: GemmaInteractionMode, validAudioClips: [GemmaAudioClip]
    ) -> GemmaMultimodalRequest {
        guard mode == .empatheticVoice else { return request }
        return GemmaMultimodalRequest(
            text: request.text, images: request.images, audioClips: validAudioClips,
            defaultMediaPrompt: "Escucha el tono y contenido de esta nota de voz y responde con cercanía."
        )
    }

    static func boundedEmpatheticAudioClips(from clips: [GemmaAudioClip]) -> [GemmaAudioClip] {
        guard let first = clips.first else { return [] }
        let maxSeconds = Double(maxEmpatheticAudioDurationSeconds)
        let measured = GemmaAudioWAVProcessor.durationSeconds(forWAVData: first.wavData)
        if first.durationSeconds > maxSeconds || measured > maxSeconds {
            if let trimmed = GemmaAudioWAVProcessor.chunkWAVData(
                first.wavData, maxDurationSeconds: maxEmpatheticAudioDurationSeconds, overlapSeconds: 0.0
            ).first {
                return [GemmaAudioClip(
                    wavData: trimmed.wavData, durationSeconds: min(trimmed.durationSeconds, maxSeconds),
                    sampleRate: trimmed.sampleRate, channelCount: trimmed.channelCount, chunkIndex: 0, totalChunks: 1
                )]
            }
            return [GemmaAudioClip(
                wavData: first.wavData, durationSeconds: maxSeconds,
                sampleRate: first.sampleRate, channelCount: first.channelCount, chunkIndex: 0, totalChunks: 1
            )]
        }
        return [GemmaAudioClip(
            wavData: first.wavData, durationSeconds: first.durationSeconds,
            sampleRate: first.sampleRate, channelCount: first.channelCount, chunkIndex: 0, totalChunks: 1
        )]
    }

    func reconfigureIfNeeded(
        runtime: any GemmaInferenceRuntime, mode: GemmaInteractionMode,
        contextualPrompt: String, effectiveThinking: inout Bool
    ) async throws {
        guard activeInteractionMode != mode else { return }
        do {
            try await runtime.reconfigureConversation(systemPrompt: contextualPrompt, enableThinking: effectiveThinking)
            activeInteractionMode = mode
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            OrbitoaEngineDiagnostics.logEngineFailure(
                stage: "reconfigureInteractionMode", configuration: activeConfiguration, error: error
            )
            effectiveThinking = false
            activeInteractionMode = .quickTask
        }
    }

    func recoverAfterPostToolError(
        error: any Error, sendContext: SendContext,
        effectiveThinking: Bool, recordedUserText: String
    ) async -> GemmaInferenceResponse? {
        let newlyCreated = Array((await sendContext.taskStore.recordedCreatedTasks()).dropFirst(sendContext.baselineCreated))
        let newPlans = Array((await sendContext.taskStore.recordedProposedPlans()).dropFirst(sendContext.baselinePlans))
        guard !newlyCreated.isEmpty || !newPlans.isEmpty else { return nil }
        OrbitoaEngineDiagnostics.logEngineFailure(
            stage: "send_post_tool_recovered", configuration: activeConfiguration, error: error
        )
        let recovered = makeResponse(
            rawReply: "", newlyCreated: newlyCreated, newPlans: newPlans, usedThinking: effectiveThinking
        )
        memoryWindow.recordTurn(userText: recordedUserText, assistantReply: recovered.replyText)
        return recovered
    }

    func executeSendWithRecovery(
        context: SendContext,
        effectiveThinking: inout Bool
    ) async throws -> String {
        do {
            return try await performSend(
                context: context, systemPrompt: context.contextualPrompt, enableThinking: effectiveThinking
            )
        } catch {
            if await shouldAbortRetry(error: error, context: context) { throw error }
            OrbitoaEngineDiagnostics.logEngineFailure(
                stage: "send_retry_reset", configuration: activeConfiguration, error: error
            )
            effectiveThinking = false
            return try await retryAfterResetOrCPUFallback(context: context)
        }
    }

    func retryAfterResetOrCPUFallback(context: SendContext) async throws -> String {
        do {
            try await context.runtime.reconfigureConversation(
                systemPrompt: systemPrompt, enableThinking: false, includeTools: true
            )
            activeInteractionMode = .quickTask
            return try await performSend(context: context, systemPrompt: systemPrompt, enableThinking: false)
        } catch {
            if await shouldAbortRetry(error: error, context: context) { throw error }
            if let plainReply = await retryWithoutToolsIfPossible(context: context, priorError: error) {
                return plainReply
            }
            guard !didFallbackToCPUBackend, !deviceCapabilities.isSimulator else { throw error }
            OrbitoaEngineDiagnostics.logEngineFailure(
                stage: "send_retry_cpu_fallback", configuration: activeConfiguration, error: error
            )
            let cpuConfig = GemmaRuntimeConfiguration.resolve(
                modelPath: context.canonicalPath,
                options: GemmaBackendSelectionOptions(
                    isSimulator: false, preferCPUForVision: true, forceCPUBackend: true,
                    maxNumTokens: GemmaRuntimeConfiguration.maximumSafeNumTokens,
                    cacheDir: cacheDirectoryOverride, enableThinking: false
                )
            )
            try await context.runtime.initialize(configuration: cpuConfig, systemPrompt: systemPrompt)
            markLoaded(path: context.canonicalPath, configuration: cpuConfig)
            do {
                return try await performSend(context: context, systemPrompt: systemPrompt, enableThinking: false)
            } catch {
                if await shouldAbortRetry(error: error, context: context) { throw error }
                if let plainReply = await retryWithoutToolsIfPossible(context: context, priorError: error) {
                    return plainReply
                }
                throw error
            }
        }
    }

    func retryWithoutToolsIfPossible(context: SendContext, priorError: any Error) async -> String? {
        OrbitoaEngineDiagnostics.logEngineFailure(
            stage: "send_retry_plain_no_tools", configuration: activeConfiguration, error: priorError
        )
        do {
            let plainPrompt = GemmaPlannerPromptBuilder.plainFallbackPrompt
            try await context.runtime.reconfigureConversation(
                systemPrompt: plainPrompt, enableThinking: false, includeTools: false
            )
            activeInteractionMode = .quickTask
            return try await performSend(context: context, systemPrompt: plainPrompt, enableThinking: false)
        } catch {
            OrbitoaEngineDiagnostics.logEngineFailure(
                stage: "send_retry_plain_no_tools_failed", configuration: activeConfiguration, error: error
            )
            return nil
        }
    }

    func shouldAbortRetry(error: any Error, context: SendContext) async -> Bool {
        if error is CancellationError || error is GemmaPlannerEngineError { return true }
        let created = await context.taskStore.recordedCreatedTasks().count
        let plans = await context.taskStore.recordedProposedPlans().count
        return created > context.baselineCreated || plans > context.baselinePlans
    }

    func performSend(
        context: SendContext,
        systemPrompt: String,
        enableThinking: Bool
    ) async throws -> String {
        let request = context.request
        let parts = context.parts
        let validAudioClips = context.validAudioClips
        let runtime = context.runtime
        return try await taskToolRegistry.withHandler(context.taskStore) {
            try Task.checkCancellation()
            if validAudioClips.count <= 1 { return try await runtime.send(parts: parts) }
            return try await Self.sendChunkedAudioRequest(
                request, validAudioClips: validAudioClips, runtime: runtime,
                systemPrompt: systemPrompt, enableThinking: enableThinking
            )
        }
    }

    func makeResponse(
        rawReply: String, newlyCreated: [GemmaCreatedTaskResult],
        newPlans: [GemmaProposedActionPlan], usedThinking: Bool
    ) -> GemmaInferenceResponse {
        let sanitized = GemmaThoughtSanitizer.stripThoughtBlocks(from: rawReply)
        let finalReply: String
        if !newPlans.isEmpty && GemmaInferenceResponse.isDegradedReply(sanitized) {
            finalReply = GemmaInferenceResponse.planPreviewConfirmationText(for: newPlans)
        } else if !newlyCreated.isEmpty && GemmaInferenceResponse.isDegradedReply(sanitized) {
            finalReply = GemmaInferenceResponse.positiveConfirmationText(for: newlyCreated)
        } else {
            finalReply = sanitized.isEmpty ? rawReply : sanitized
        }
        return GemmaInferenceResponse(
            replyText: finalReply, usedCPUFallbackForVision: didFallbackToCPUVision,
            usedCPUBackendFallback: didFallbackToCPUBackend,
            wasInterruptedByMemoryWarning: interruptedDuringActiveTurn,
            createdTasks: newlyCreated, proposedPlans: newPlans, usedThinkingMode: usedThinking
        )
    }

    func candidateConfigurations(for canonicalPath: String) -> [GemmaRuntimeConfiguration] {
        let specs: [(preferCPUVision: Bool, forceCPU: Bool)] = deviceCapabilities.isSimulator
            ? [(true, true)] : [(false, false), (true, false), (true, true)]
        return specs.map { spec in
            let options = GemmaBackendSelectionOptions(
                isSimulator: deviceCapabilities.isSimulator, preferCPUForVision: spec.preferCPUVision,
                forceCPUBackend: spec.forceCPU, maxNumTokens: GemmaRuntimeConfiguration.maximumSafeNumTokens,
                cacheDir: cacheDirectoryOverride
            )
            return GemmaRuntimeConfiguration.resolve(modelPath: canonicalPath, options: options)
        }
    }

    static func sendChunkedAudioRequest(
        _ request: GemmaMultimodalRequest, validAudioClips: [GemmaAudioClip],
        runtime: any GemmaInferenceRuntime, systemPrompt: String, enableThinking: Bool
    ) async throws -> String {
        let total = validAudioClips.count
        var accumulatedContext: [String] = []
        accumulatedContext.reserveCapacity(max(0, total - 1))
        for index in 0 ..< (total - 1) {
            try Task.checkCancellation()
            let prompt = "Audio part \(index + 1) of \(total): list EVERY task, deliverable, "
                + "subtask, milestone, and timing detail mentioned as concise bullet points without omitting items."
            let chunkReply = try await runtime.send(parts: [.audio(validAudioClips[index].wavData), .text(prompt)])
            let trimmed = GemmaThoughtSanitizer.stripThoughtBlocks(from: chunkReply)
            if !trimmed.isEmpty { accumulatedContext.append(trimmed) }
            do {
                try await runtime.reconfigureConversation(systemPrompt: systemPrompt, enableThinking: enableThinking)
            } catch {
                OrbitoaEngineDiagnostics.logEngineFailure(stage: "chunkReset", configuration: nil, error: error)
            }
        }

        try Task.checkCancellation()
        let lastClip = validAudioClips[total - 1]
        let imageParts = request.images.filter { !$0.isEmpty }.map { GemmaMessagePart.image($0) }
        let trimmedUserText = request.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let basePrompt = trimmedUserText.isEmpty ? request.defaultMediaPrompt : trimmedUserText
        let finalPrompt = accumulatedContext.isEmpty
            ? basePrompt
            : "Earlier audio context:\n\(accumulatedContext.joined(separator: "\n"))\n\n\(basePrompt)"

        var finalParts: [GemmaMessagePart] = []
        finalParts.reserveCapacity(imageParts.count + 2)
        finalParts.append(contentsOf: imageParts)
        finalParts.append(.audio(lastClip.wavData))
        finalParts.append(.text(finalPrompt))
        return try await runtime.send(parts: finalParts)
    }

    func markLoaded(path: String, configuration: GemmaRuntimeConfiguration) {
        isSessionLoaded = true
        loadedModelPath = path
        activeConfiguration = configuration
        activeInteractionMode = configuration.enableThinking ? .strategicPlan : .quickTask
        didFallbackToCPUVision = !deviceCapabilities.isSimulator && configuration.visionBackend == .cpu
        didFallbackToCPUBackend = !deviceCapabilities.isSimulator && configuration.backend == .cpu
    }

    func clearLoadedState() {
        isSessionLoaded = false
        didFallbackToCPUVision = false
        didFallbackToCPUBackend = false
        loadedModelPath = nil
        activeConfiguration = nil
        activeInteractionMode = .quickTask
    }
}
