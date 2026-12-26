import Foundation

/// Off-main-actor inference orchestrator managing model validation, fallback, tool binding, and RAM guards.
public actor NebliiPlannerEngine {
    public static let shared = NebliiPlannerEngine()

    public let deviceCapabilities: NebliiDeviceCapabilities
    public private(set) var isSessionLoaded = false
    public private(set) var didFallbackToCPUVision = false
    public private(set) var didFallbackToCPUBackend = false
    public private(set) var memoryWarningCount = 0

    private let runtime: (any NebliiInferenceRuntime)?
    private let taskToolRegistry: NebliiTaskToolRegistry
    private let systemPrompt: String
    private let memoryObserver: MemoryWarningObserverBox?
    private let minimumModelBytes: Int64
    private let cacheDirectoryOverride: String?
    private var loadedModelPath: String?
    private var activeConfiguration: NebliiRuntimeConfiguration?
    private var activeInteractionMode: NebliiInteractionMode = .quickTask
    private var interruptedDuringActiveTurn = false
    private var activeTurnDepth = 0
    private var pendingMemoryRelease = false
    private var memoryWindow = NebliiConversationMemoryWindow()

    public init(
        runtime: (any NebliiInferenceRuntime)? = nil,
        capabilities: NebliiDeviceCapabilities = .current,
        taskToolRegistry: NebliiTaskToolRegistry = .shared,
        observeMemoryWarnings: Bool = true,
        minimumModelBytes: Int64 = NebliiModelFileValidator.defaultMinimumValidBytes,
        cacheDirectoryOverride: String? = nil
    ) {
        if let runtime {
            self.runtime = runtime
        } else {
            #if (canImport(MLXVLM) || canImport(MLXLLM)) && canImport(MLXLMCommon)
            self.runtime = LiveMLXInferenceRuntime()
            #else
            self.runtime = nil
            #endif
        }
        self.deviceCapabilities = capabilities
        self.taskToolRegistry = taskToolRegistry
        self.systemPrompt = NebliiPlannerPromptBuilder.systemPrompt
        self.memoryObserver = observeMemoryWarnings ? MemoryWarningObserverBox() : nil
        self.minimumModelBytes = minimumModelBytes
        self.cacheDirectoryOverride = cacheDirectoryOverride
        memoryObserver?.startObserving { [weak self] in Task { await self?.handleMemoryWarning() } }
    }

    deinit { memoryObserver?.invalidate() }

    /// Initializes the inference engine for `modelURL`, falling back cleanly on backend initialization errors.
    public func prepare(modelURL: URL) async throws {
        try Task.checkCancellation()
        let canonicalPath = try NebliiModelFileValidator.validatedCanonicalPath(
            for: modelURL,
            minimumBytes: minimumModelBytes
        )
        guard let runtime else { throw NebliiPlannerEngineError.runtimeUnavailable }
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
                NebliiEngineDiagnostics.logEngineFailure(stage: "prepare", configuration: configuration, error: error)
                lastError = error
            }
        }
        clearLoadedState()
        throw NebliiPlannerEngineError.initializationFailed(lastError?.localizedDescription ?? "Initialization failed")
    }

    /// Backwards-compatible entry point mapping `enableThinking` to `.strategicPlan` or `.quickTask`.
    public func send(
        _ request: NebliiMultimodalRequest,
        modelURL: URL,
        taskStore: any NebliiTaskStoreServing,
        enableThinking: Bool
    ) async throws -> NebliiInferenceResponse {
        try await send(
            request,
            modelURL: modelURL,
            taskStore: taskStore,
            mode: enableThinking ? .strategicPlan : .quickTask
        )
    }

    /// Sends a multimodal request (text + images) through `runtime` using the prompt and thinking budget for `mode`.
    public func send(
        _ request: NebliiMultimodalRequest,
        modelURL: URL,
        taskStore: any NebliiTaskStoreServing,
        mode: NebliiInteractionMode = .quickTask
    ) async throws -> NebliiInferenceResponse {
        try Task.checkCancellation()
        let parts = request.orderedParts()
        guard !parts.isEmpty else { throw NebliiPlannerEngineError.emptyRequest }

        let canonicalPath = try NebliiModelFileValidator.validatedCanonicalPath(
            for: modelURL,
            minimumBytes: minimumModelBytes
        )
        activeTurnDepth += 1
        interruptedDuringActiveTurn = false
        do {
            let response = try await executeTurn(
                request: request, modelURL: modelURL,
                canonicalPath: canonicalPath, taskStore: taskStore, mode: mode
            )
            await endActiveTurn()
            return response
        } catch {
            await endActiveTurn()
            throw error
        }
    }

    /// Runs an isolated, tool-free one-shot completion without altering the main conversation session.
    public func completeOneShot(
        systemPrompt: String,
        userPrompt: String,
        modelURL: URL,
        maxTokens: Int = 256
    ) async throws -> String {
        try Task.checkCancellation()
        let canonicalPath = try NebliiModelFileValidator.validatedCanonicalPath(
            for: modelURL,
            minimumBytes: minimumModelBytes
        )
        if !isSessionLoaded || loadedModelPath != canonicalPath {
            try await prepare(modelURL: modelURL)
        }
        guard let runtime else { throw NebliiPlannerEngineError.runtimeUnavailable }
        return try await runtime.completeOneShot(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            maxTokens: maxTokens
        )
    }

    /// Resets conversation history while keeping the underlying loaded model ready.
    public func resetConversation() async throws {
        guard let runtime, isSessionLoaded else { throw NebliiPlannerEngineError.runtimeUnavailable }
        memoryWindow.clear()
        do {
            try await runtime.resetConversation(systemPrompt: systemPrompt)
            activeInteractionMode = .quickTask
        } catch let engineError as NebliiPlannerEngineError {
            NebliiEngineDiagnostics.logEngineFailure(
                stage: "resetConversation", configuration: activeConfiguration, error: engineError
            )
            await releaseSession()
            throw engineError
        } catch {
            NebliiEngineDiagnostics.logEngineFailure(
                stage: "resetConversation", configuration: activeConfiguration, error: error
            )
            let memHit = interruptedDuringActiveTurn
            await releaseSession()
            throw NebliiInferenceFailureClassifier.classify(
                error,
                wasInterruptedByMemoryWarning: memHit,
                isSessionReset: true
            )
        }
    }

    /// Releases native runtime handles so memory can be reclaimed cleanly.
    public func releaseSession() async {
        pendingMemoryRelease = false
        await runtime?.close()
        memoryWindow.clear()
        isSessionLoaded = false
        loadedModelPath = nil
        activeConfiguration = nil
        activeInteractionMode = .quickTask
    }

    /// Responds to iOS low-memory warnings, deferring session teardown while a turn is active.
    public func handleMemoryWarning() async {
        memoryWarningCount += 1
        interruptedDuringActiveTurn = true
        if activeTurnDepth > 0 {
            pendingMemoryRelease = true
            return
        }
        await releaseSession()
    }
}

private extension NebliiPlannerEngine {
    struct SendContext {
        let parts: [NebliiMessagePart]
        let canonicalPath: String
        let runtime: any NebliiInferenceRuntime
        let taskStore: any NebliiTaskStoreServing
        let contextualPrompt: String
        let baselineCreated: Int
        let baselinePlans: Int
        let baselineWorkspacePlans: Int
    }

    static func basePrompt(for mode: NebliiInteractionMode, defaultSystemPrompt: String) -> String {
        switch mode {
        case .quickTask: return defaultSystemPrompt
        case .strategicPlan: return NebliiPlannerPromptBuilder.strategicThinkingPrompt
        case .empatheticVoice: return NebliiPlannerPromptBuilder.empatheticVoicePrompt
        }
    }

    func reconfigureIfNeeded(
        runtime: any NebliiInferenceRuntime,
        mode: NebliiInteractionMode,
        contextualPrompt: String,
        effectiveThinking: inout Bool
    ) async throws {
        guard activeInteractionMode != mode else { return }
        do {
            try await runtime.reconfigureConversation(
                systemPrompt: contextualPrompt,
                enableThinking: effectiveThinking
            )
            activeInteractionMode = mode
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            NebliiEngineDiagnostics.logEngineFailure(
                stage: "reconfigureInteractionMode", configuration: activeConfiguration, error: error
            )
            effectiveThinking = false
            activeInteractionMode = .quickTask
        }
    }

    func recoverAfterPostToolError(
        error: any Error,
        sendContext: SendContext,
        effectiveThinking: Bool,
        recordedUserText: String
    ) async -> NebliiInferenceResponse? {
        let newlyCreated = Array((await sendContext.taskStore.recordedCreatedTasks()).dropFirst(sendContext.baselineCreated))
        let newPlans = Array((await sendContext.taskStore.recordedProposedPlans()).dropFirst(sendContext.baselinePlans))
        let newWorkspacePlans = Array(
            (await sendContext.taskStore.recordedWorkspacePlans()).dropFirst(sendContext.baselineWorkspacePlans)
        )
        guard !newlyCreated.isEmpty || !newPlans.isEmpty || !newWorkspacePlans.isEmpty else { return nil }
        NebliiEngineDiagnostics.logEngineFailure(
            stage: "send_post_tool_recovered", configuration: activeConfiguration, error: error
        )
        let recovered = makeResponse(
            rawReply: "",
            newlyCreated: newlyCreated,
            newPlans: newPlans,
            newWorkspacePlans: newWorkspacePlans,
            usedThinking: effectiveThinking,
            userRequestText: recordedUserText
        )
        memoryWindow.recordTurn(userText: recordedUserText, assistantReply: recovered.replyText)
        return recovered
    }

    func executeSendWithRecovery(
        context: SendContext,
        effectiveThinking: inout Bool
    ) async throws -> String {
        do {
            return try await performSend(context: context)
        } catch {
            if await shouldAbortRetry(error: error, context: context) { throw error }
            NebliiEngineDiagnostics.logEngineFailure(
                stage: "send_retry_reset", configuration: activeConfiguration, error: error
            )
            effectiveThinking = false
            return try await retryAfterResetOrCPUFallback(context: context)
        }
    }

    func retryAfterResetOrCPUFallback(context: SendContext) async throws -> String {
        do {
            try await context.runtime.reconfigureConversation(systemPrompt: systemPrompt, enableThinking: false)
            activeInteractionMode = .quickTask
            return try await performSend(context: context)
        } catch {
            if await shouldAbortRetry(error: error, context: context) { throw error }
            guard !didFallbackToCPUBackend, !deviceCapabilities.isSimulator else { throw error }
            NebliiEngineDiagnostics.logEngineFailure(
                stage: "send_retry_cpu_fallback", configuration: activeConfiguration, error: error
            )
            let cpuConfig = NebliiRuntimeConfiguration.resolve(
                modelPath: context.canonicalPath,
                options: NebliiBackendSelectionOptions(
                    isSimulator: false,
                    preferCPUForVision: true,
                    forceCPUBackend: true,
                    maxNumTokens: NebliiRuntimeConfiguration.maximumSafeNumTokens,
                    cacheDir: cacheDirectoryOverride,
                    enableThinking: false,
                    tier: deviceCapabilities.selectedTier
                )
            )
            try await context.runtime.initialize(configuration: cpuConfig, systemPrompt: systemPrompt)
            markLoaded(path: context.canonicalPath, configuration: cpuConfig)
            return try await performSend(context: context)
        }
    }

    func shouldAbortRetry(error: any Error, context: SendContext) async -> Bool {
        if error is CancellationError || error is NebliiPlannerEngineError { return true }
        let created = await context.taskStore.recordedCreatedTasks().count
        let plans = await context.taskStore.recordedProposedPlans().count
        let workspacePlans = await context.taskStore.recordedWorkspacePlans().count
        return created > context.baselineCreated
            || plans > context.baselinePlans
            || workspacePlans > context.baselineWorkspacePlans
    }

    func performSend(context: SendContext) async throws -> String {
        let parts = context.parts
        let runtime = context.runtime
        return try await taskToolRegistry.withHandler(context.taskStore) {
            try Task.checkCancellation()
            return try await runtime.send(parts: parts)
        }
    }

    func makeResponse(
        rawReply: String,
        newlyCreated: [NebliiCreatedTaskResult],
        newPlans: [NebliiProposedActionPlan],
        newWorkspacePlans: [NebliiProposedWorkspacePlan] = [],
        usedThinking: Bool,
        userRequestText: String
    ) -> NebliiInferenceResponse {
        let sanitized = NebliiThoughtSanitizer.stripThoughtBlocks(from: rawReply)
        var resolvedPlans = newPlans
        if resolvedPlans.isEmpty,
           newWorkspacePlans.isEmpty,
           newlyCreated.isEmpty,
           let extracted = NebliiActionPlanTextExtractor.extractPlanIfStructured(
               from: sanitized,
               userRequestText: userRequestText
           ) {
            resolvedPlans = [extracted]
        }

        let finalReply: String
        if !newWorkspacePlans.isEmpty {
            let needsCompact = NebliiInferenceResponse.isDegradedReply(sanitized)
                || NebliiActionPlanTextExtractor.shouldReplaceVerbosePlanReply(sanitized)
            finalReply = needsCompact
                ? NebliiInferenceResponse.workspaceChangesConfirmationText(
                    for: newWorkspacePlans, userRequestText: userRequestText
                )
                : NebliiActionPlanTextExtractor.sanitizeDisplayMarkdown(sanitized)
        } else if let firstPlan = resolvedPlans.first {
            let needsCompact = newPlans.isEmpty
                || NebliiInferenceResponse.isDegradedReply(sanitized)
                || NebliiActionPlanTextExtractor.shouldReplaceVerbosePlanReply(sanitized)
            finalReply = needsCompact
                ? NebliiActionPlanTextExtractor.compactSummary(for: firstPlan, userRequestText: userRequestText)
                : NebliiActionPlanTextExtractor.sanitizeDisplayMarkdown(sanitized)
        } else if !newlyCreated.isEmpty && NebliiInferenceResponse.isDegradedReply(sanitized) {
            finalReply = NebliiInferenceResponse.positiveConfirmationText(for: newlyCreated, userRequestText: userRequestText)
        } else {
            let base = sanitized.isEmpty ? rawReply : sanitized
            finalReply = NebliiActionPlanTextExtractor.sanitizeDisplayMarkdown(base)
        }
        return NebliiInferenceResponse(
            replyText: finalReply,
            usedCPUFallbackForVision: didFallbackToCPUVision,
            usedCPUBackendFallback: didFallbackToCPUBackend,
            wasInterruptedByMemoryWarning: interruptedDuringActiveTurn,
            createdTasks: newlyCreated,
            proposedPlans: resolvedPlans,
            proposedWorkspacePlans: newWorkspacePlans,
            usedThinkingMode: usedThinking
        )
    }

    func candidateConfigurations(for canonicalPath: String) -> [NebliiRuntimeConfiguration] {
        let specs: [(preferCPUVision: Bool, forceCPU: Bool)] = deviceCapabilities.isSimulator
            ? [(true, true)] : [(false, false), (true, false), (true, true)]
        return specs.map { spec in
            let options = NebliiBackendSelectionOptions(
                isSimulator: deviceCapabilities.isSimulator,
                preferCPUForVision: spec.preferCPUVision,
                forceCPUBackend: spec.forceCPU,
                maxNumTokens: NebliiRuntimeConfiguration.maximumSafeNumTokens,
                cacheDir: cacheDirectoryOverride,
                tier: deviceCapabilities.selectedTier
            )
            return NebliiRuntimeConfiguration.resolve(modelPath: canonicalPath, options: options)
        }
    }

    func markLoaded(path: String, configuration: NebliiRuntimeConfiguration) {
        isSessionLoaded = true
        loadedModelPath = path
        activeConfiguration = configuration
        activeInteractionMode = configuration.enableThinking ? .strategicPlan : .quickTask
        didFallbackToCPUVision = !deviceCapabilities.isSimulator && configuration.visionBackend == .cpu
        didFallbackToCPUBackend = !deviceCapabilities.isSimulator && configuration.backend == .cpu
    }

    func endActiveTurn() async {
        activeTurnDepth = max(0, activeTurnDepth - 1)
        if activeTurnDepth == 0 && pendingMemoryRelease {
            pendingMemoryRelease = false
            await releaseSession()
        }
    }

    func executeTurn(
        request: NebliiMultimodalRequest, modelURL: URL,
        canonicalPath: String, taskStore: any NebliiTaskStoreServing, mode: NebliiInteractionMode
    ) async throws -> NebliiInferenceResponse {
        let parts = request.orderedParts()
        if !isSessionLoaded || loadedModelPath != canonicalPath { try await prepare(modelURL: modelURL) }
        guard let runtime else { throw NebliiPlannerEngineError.runtimeUnavailable }

        var effectiveThinking = mode == .empatheticVoice ? false : mode.enablesThinking
        let basePrompt = Self.basePrompt(for: mode, defaultSystemPrompt: systemPrompt)
        let contextualPrompt = memoryWindow.augmentedSystemPrompt(basePrompt: basePrompt)
        try await reconfigureIfNeeded(
            runtime: runtime, mode: mode, contextualPrompt: contextualPrompt, effectiveThinking: &effectiveThinking
        )

        let baselineCreated = await taskStore.recordedCreatedTasks().count
        let baselinePlans = await taskStore.recordedProposedPlans().count
        let baselineWorkspacePlans = await taskStore.recordedWorkspacePlans().count
        let sendContext = SendContext(
            parts: parts, canonicalPath: canonicalPath, runtime: runtime, taskStore: taskStore,
            contextualPrompt: contextualPrompt, baselineCreated: baselineCreated,
            baselinePlans: baselinePlans, baselineWorkspacePlans: baselineWorkspacePlans
        )
        let rawReplyText: String
        do {
            rawReplyText = try await executeSendWithRecovery(context: sendContext, effectiveThinking: &effectiveThinking)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if let recovered = await recoverAfterPostToolError(
                error: error, sendContext: sendContext, effectiveThinking: effectiveThinking, recordedUserText: request.text
            ) {
                return recovered
            }
            NebliiEngineDiagnostics.logEngineFailure(stage: "send", configuration: activeConfiguration, error: error)
            if let engineError = error as? NebliiPlannerEngineError {
                if engineError == .runtimeUnavailable && interruptedDuringActiveTurn {
                    throw NebliiPlannerEngineError.memoryPressure("Session interrupted by memory warning.")
                }
                throw engineError
            }
            let memHit = interruptedDuringActiveTurn
            await releaseSession()
            throw NebliiInferenceFailureClassifier.classify(error, wasInterruptedByMemoryWarning: memHit)
        }

        let newlyCreated = Array((await taskStore.recordedCreatedTasks()).dropFirst(baselineCreated))
        let newPlans = Array((await taskStore.recordedProposedPlans()).dropFirst(baselinePlans))
        let newWorkspacePlans = Array((await taskStore.recordedWorkspacePlans()).dropFirst(baselineWorkspacePlans))
        try NebliiInferenceFailureClassifier.validateVisibleReply(
            rawReplyText, createdCount: newlyCreated.count,
            plansCount: newPlans.count, workspacePlansCount: newWorkspacePlans.count
        )
        let response = makeResponse(
            rawReply: rawReplyText, newlyCreated: newlyCreated, newPlans: newPlans,
            newWorkspacePlans: newWorkspacePlans, usedThinking: effectiveThinking, userRequestText: request.text
        )
        memoryWindow.recordTurn(userText: request.text, assistantReply: response.replyText)
        return response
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
