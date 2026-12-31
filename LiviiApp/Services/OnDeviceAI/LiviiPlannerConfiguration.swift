import Foundation
#if canImport(os)
import os
#endif

/// Execution backend selected for on-device language and vision pipelines.
public enum LiviiBackendKind: String, Equatable, Sendable {
    case gpu
    case cpu
}

/// Interaction mode selecting system prompt, thinking budget, and guardrails.
public enum LiviiInteractionMode: Equatable, Sendable {
    case quickTask
    case strategicPlan
    case empatheticVoice

    public var enablesThinking: Bool {
        self == .strategicPlan
    }
}

/// Options controlling hardware backend selection, model tier, and token limits.
public struct LiviiBackendSelectionOptions: Equatable, Sendable {
    public let isSimulator: Bool
    public let preferCPUForVision: Bool
    public let forceCPUBackend: Bool
    public let maxNumTokens: Int
    public let cacheDir: String?
    public let enableThinking: Bool
    public let tier: LiviiModelTier

    public init(
        isSimulator: Bool,
        preferCPUForVision: Bool = false,
        forceCPUBackend: Bool = false,
        maxNumTokens: Int = LiviiRuntimeConfiguration.defaultMaxNumTokens,
        cacheDir: String? = nil,
        enableThinking: Bool = false,
        tier: LiviiModelTier = .compact2B
    ) {
        self.isSimulator = isSimulator
        self.preferCPUForVision = preferCPUForVision
        self.forceCPUBackend = forceCPUBackend
        self.maxNumTokens = maxNumTokens
        self.cacheDir = cacheDir
        self.enableThinking = enableThinking
        self.tier = tier
    }
}

/// Hardware backend, model tier, and conversation configuration resolved for `LiveMLXInferenceRuntime`.
public struct LiviiRuntimeConfiguration: Equatable, Sendable {
    public static let defaultMaxNumTokens: Int = 2048
    public static let maximumSafeNumTokens: Int = 4096
    public static let engineCacheDirectoryName = "LiviiEngineCache"

    public let modelPath: String
    public let modelIdentifier: String
    public let tier: LiviiModelTier
    public let modelDescriptor: LiviiModelDescriptor
    public let backend: LiviiBackendKind
    public let visionBackend: LiviiBackendKind
    public let maxNumTokens: Int
    public let cacheDir: String
    public let enableThinking: Bool

    public init(
        modelPath: String,
        modelIdentifier: String? = nil,
        tier: LiviiModelTier = .compact2B,
        modelDescriptor: LiviiModelDescriptor? = nil,
        backend: LiviiBackendKind,
        visionBackend: LiviiBackendKind,
        maxNumTokens: Int = LiviiRuntimeConfiguration.defaultMaxNumTokens,
        cacheDir: String? = nil,
        enableThinking: Bool = false
    ) {
        let resolvedDescriptor = modelDescriptor ?? tier.descriptor
        self.modelPath = modelPath
        self.modelIdentifier = modelIdentifier ?? resolvedDescriptor.huggingFaceRepo
        self.tier = tier
        self.modelDescriptor = resolvedDescriptor
        self.backend = backend
        self.visionBackend = visionBackend
        self.maxNumTokens = min(max(256, maxNumTokens), Self.maximumSafeNumTokens)
        self.cacheDir = Self.validatedCacheDirectory(cacheDir)
        self.enableThinking = enableThinking
    }

    private static func validatedCacheDirectory(
        _ requested: String?,
        fileManager: FileManager = .default
    ) -> String {
        guard let trimmed = requested?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return resolveEngineCacheDirectory(fileManager: fileManager)
        }
        let dirURL = URL(fileURLWithPath: trimmed, isDirectory: true)
        var isDir: ObjCBool = false
        if fileManager.fileExists(atPath: dirURL.path, isDirectory: &isDir) {
            if isDir.boolValue && fileManager.isWritableFile(atPath: dirURL.path) { return trimmed }
            return resolveEngineCacheDirectory(fileManager: fileManager)
        }
        do {
            try fileManager.createDirectory(at: dirURL, withIntermediateDirectories: true)
            if fileManager.isWritableFile(atPath: dirURL.path) { return trimmed }
        } catch {
            LiviiEngineDiagnostics.logEngineFailure(stage: "cacheDir", configuration: nil, error: error)
        }
        return resolveEngineCacheDirectory(fileManager: fileManager)
    }

    /// Resolves and creates a writable app-private engine cache directory under Caches.
    public static func resolveEngineCacheDirectory(
        fileManager: FileManager = .default,
        cachesDirectoryURL: URL? = nil
    ) -> String {
        let baseURL = cachesDirectoryURL
            ?? fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        let cacheURL = baseURL.appendingPathComponent(engineCacheDirectoryName, isDirectory: true)
        do {
            try fileManager.createDirectory(at: cacheURL, withIntermediateDirectories: true)
        } catch {
            LiviiLog.warning(
                category: "LiviiPlannerConfiguration",
                "Failed creating engine cache directory: \(error.localizedDescription)"
            )
        }
        return cacheURL.path
    }

    /// Resolves CPU-only Simulator defaults or Metal-accelerated device defaults with optional CPU vision fallback.
    public static func resolve(
        modelPath: String,
        isSimulator: Bool,
        preferCPUForVision: Bool = false,
        cacheDir: String? = nil,
        tier: LiviiModelTier = .compact2B
    ) -> LiviiRuntimeConfiguration {
        let options = LiviiBackendSelectionOptions(
            isSimulator: isSimulator,
            preferCPUForVision: preferCPUForVision,
            cacheDir: cacheDir,
            tier: tier
        )
        return resolve(modelPath: modelPath, options: options)
    }

    /// Resolves runtime configuration from structured backend selection options.
    public static func resolve(
        modelPath: String,
        options: LiviiBackendSelectionOptions
    ) -> LiviiRuntimeConfiguration {
        if options.isSimulator || options.forceCPUBackend {
            return LiviiRuntimeConfiguration(
                modelPath: modelPath,
                tier: options.tier,
                backend: .cpu,
                visionBackend: .cpu,
                maxNumTokens: options.maxNumTokens,
                cacheDir: options.cacheDir,
                enableThinking: options.enableThinking
            )
        }
        return LiviiRuntimeConfiguration(
            modelPath: modelPath,
            tier: options.tier,
            backend: .gpu,
            visionBackend: options.preferCPUForVision ? .cpu : .gpu,
            maxNumTokens: options.maxNumTokens,
            cacheDir: options.cacheDir,
            enableThinking: options.enableThinking
        )
    }
}

/// Device RAM, safe headroom, thermal state, simulator probe, and resolved on-device model tier.
public struct LiviiDeviceCapabilities: Equatable, Sendable {
    public static let minimumRecommendedRAMBytes: UInt64 = 6 * 1024 * 1024 * 1024

    public let hardwareIdentifier: String
    public let physicalMemoryBytes: UInt64
    public let availableMemoryBytes: UInt64?
    public let thermalState: ProcessInfo.ThermalState
    public let isSimulator: Bool
    public let memoryBudget: LiviiMemoryBudget
    public let selectedTier: LiviiModelTier

    public init(
        physicalMemoryBytes: UInt64,
        availableMemoryBytes: UInt64? = nil,
        isSimulator: Bool,
        hardwareIdentifier: String = "unknown",
        thermalState: ProcessInfo.ThermalState = .nominal
    ) {
        let snapshot = DeviceMemorySnapshot(
            hardwareIdentifier: hardwareIdentifier,
            physicalMemoryBytes: physicalMemoryBytes,
            availableMemoryBytes: availableMemoryBytes,
            thermalState: thermalState
        )
        let budget = DeviceMemoryPolicy.resolve(snapshot: snapshot)
        self.hardwareIdentifier = hardwareIdentifier
        self.physicalMemoryBytes = physicalMemoryBytes
        self.availableMemoryBytes = availableMemoryBytes
        self.thermalState = thermalState
        self.isSimulator = isSimulator
        self.memoryBudget = budget
        self.selectedTier = budget.recommendedTier
    }

    public var physicalMemoryGB: Double { Double(physicalMemoryBytes) / Double(1024 * 1024 * 1024) }
    public var isBelowRecommendedRAM: Bool { physicalMemoryBytes < Self.minimumRecommendedRAMBytes }

    /// User-facing mode label (`"Standard mode"` or `"Advanced mode"`), never exposing internal model names.
    public var userFacingModeLabel: String { selectedTier.userFacingModeLabel }

    public var ramWarningMessage: String? {
        guard isBelowRecommendedRAM else { return nil }
        let formattedGB = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), physicalMemoryGB)
        return "This device has \(formattedGB) GB of memory. Livii works best with at least 6.0 GB."
    }

    public static var current: LiviiDeviceCapabilities {
        #if targetEnvironment(simulator)
        let runningInSimulator = true
        #else
        let runningInSimulator = false
        #endif
        let snapshot = DeviceMemorySnapshot.current()
        return LiviiDeviceCapabilities(
            physicalMemoryBytes: snapshot.physicalMemoryBytes,
            availableMemoryBytes: snapshot.availableMemoryBytes,
            isSimulator: runningInSimulator,
            hardwareIdentifier: snapshot.hardwareIdentifier,
            thermalState: snapshot.thermalState
        )
    }
}

/// Ordered multimodal content unit sent to the inference runtime (text and images only).
public enum LiviiMessagePart: Equatable, Sendable {
    case image(Data)
    case text(String)
}

/// Multimodal user turn enforcing `[image..., text]` ordering (up to 12 images; zero audio clips).
public struct LiviiMultimodalRequest: Equatable, Sendable {
    public static let maxImages = 12

    public let text: String
    public let images: [Data]
    public let defaultMediaPrompt: String

    public init(
        text: String = "",
        images: [Data] = [],
        defaultMediaPrompt: String =
            "Analyze this content and organize the tasks using the available tools."
    ) {
        self.text = text
        self.images = Array(images.prefix(Self.maxImages))
        self.defaultMediaPrompt = defaultMediaPrompt
    }

    /// Produces parts strictly ordered as images followed by user text (or default prompt if image-only).
    public func orderedParts() -> [LiviiMessagePart] {
        let imageParts = images.filter { !$0.isEmpty }.map { LiviiMessagePart.image($0) }
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if imageParts.isEmpty && trimmedText.isEmpty { return [] }

        var parts: [LiviiMessagePart] = []
        parts.reserveCapacity(imageParts.count + 1)
        parts.append(contentsOf: imageParts)
        parts.append(.text(trimmedText.isEmpty ? defaultMediaPrompt : trimmedText))
        return parts
    }
}

/// Response metadata returned by `LiviiPlannerEngine` after a turn completes.
public struct LiviiInferenceResponse: Equatable, Sendable {
    public let replyText: String
    public let usedCPUFallbackForVision: Bool
    public let usedCPUBackendFallback: Bool
    public let wasInterruptedByMemoryWarning: Bool
    public let createdTasks: [LiviiCreatedTaskResult]
    public let proposedPlans: [LiviiProposedActionPlan]
    public let proposedWorkspacePlans: [LiviiProposedWorkspacePlan]
    public let usedThinkingMode: Bool

    public init(
        replyText: String,
        usedCPUFallbackForVision: Bool = false,
        usedCPUBackendFallback: Bool = false,
        wasInterruptedByMemoryWarning: Bool = false,
        createdTasks: [LiviiCreatedTaskResult] = [],
        proposedPlans: [LiviiProposedActionPlan] = [],
        proposedWorkspacePlans: [LiviiProposedWorkspacePlan] = [],
        usedThinkingMode: Bool = false
    ) {
        self.replyText = replyText
        self.usedCPUFallbackForVision = usedCPUFallbackForVision
        self.usedCPUBackendFallback = usedCPUBackendFallback
        self.wasInterruptedByMemoryWarning = wasInterruptedByMemoryWarning
        self.createdTasks = createdTasks
        self.proposedPlans = proposedPlans
        self.proposedWorkspacePlans = proposedWorkspacePlans
        self.usedThinkingMode = usedThinkingMode
    }

    /// Detects blank or raw tool-call/JSON replies that should be replaced with clean user confirmation.
    public static func isDegradedReply(_ text: String) -> Bool {
        let trimmed = LiviiThoughtSanitizer.stripThoughtBlocks(from: text)
        if trimmed.isEmpty { return true }
        let lowered = trimmed.lowercased()
        let rawPrefixes = [
            "{", "[", "```json", "<tool_call", "<function=", "<|call:", "call:default_api",
            "call:create_task", "call:add_subtasks_to_task", "call:list_today_tasks", "call:create_action_plan",
            "call:get_workspace_snapshot", "call:propose_workspace_changes",
            "call:list_calendar_events", "call:propose_calendar_changes", "call:get_weather"
        ]
        return rawPrefixes.contains { lowered.hasPrefix($0) }
    }

    /// Builds a concise preview confirmation message for structured plans awaiting user approval.
    public static func planPreviewConfirmationText(
        for plans: [LiviiProposedActionPlan],
        userRequestText: String = ""
    ) -> String {
        let signal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (plans.first?.planTitle ?? "") : userRequestText
        let spanish = LiviiActionPlanTextExtractor.isLikelySpanish(signal)
        guard let first = plans.first else {
            return spanish
                ? "Livii preparó un plan estructurado para que lo revises."
                : "Livii prepared a structured plan for your review."
        }
        let taskCount = plans.reduce(0) { $0 + $1.tasks.count }
        let subCount = plans.reduce(0) { $0 + $1.totalSubtaskCount }
        if spanish {
            let taskWord = taskCount == 1 ? "tarea principal" : "tareas principales"
            let subWord = subCount == 1 ? "subtarea" : "subtareas"
            return "Organicé \"\(first.planTitle)\" en \(taskCount) \(taskWord) y \(subCount) \(subWord). "
                + "Revísalo abajo y confirma cuando quieras agregarlo."
        }
        let taskWord = taskCount == 1 ? "main task" : "main tasks"
        let subWord = subCount == 1 ? "subtask" : "subtasks"
        return "I organized \"\(first.planTitle)\" into \(taskCount) \(taskWord) and \(subCount) \(subWord). "
            + "Review it below and confirm whenever you're ready to add it."
    }

    /// Builds a concise, positive confirmation message listing tasks persisted during the turn.
    public static func positiveConfirmationText(
        for tasks: [LiviiCreatedTaskResult],
        userRequestText: String = ""
    ) -> String {
        let signal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? tasks.map(\.title).joined(separator: " ") : userRequestText
        let spanish = LiviiActionPlanTextExtractor.isLikelySpanish(signal)
        guard let first = tasks.first else {
            return spanish ? "Livii actualizó tus tareas." : "Livii updated your tasks."
        }
        if spanish {
            if tasks.count == 1 {
                return "Livii agregó \(first.emoji) \"\(first.title)\" a tu plan."
            }
            let titles = tasks.prefix(3).map { "\"\($0.title)\"" }.joined(separator: ", ")
            let extra = tasks.count > 3 ? " y \(tasks.count - 3) más" : ""
            return "Livii agregó \(tasks.count) tareas a tu plan: \(titles)\(extra)."
        }
        if tasks.count == 1 {
            return "Livii added \(first.emoji) \"\(first.title)\" to your plan."
        }
        let titles = tasks.prefix(3).map { "\"\($0.title)\"" }.joined(separator: ", ")
        let extra = tasks.count > 3 ? " and \(tasks.count - 3) more" : ""
        return "Livii added \(tasks.count) tasks to your plan: \(titles)\(extra)."
    }

    /// Builds a concise preview confirmation message for workspace change batches awaiting user approval.
    public static func workspaceChangesConfirmationText(
        for plans: [LiviiProposedWorkspacePlan],
        userRequestText: String = ""
    ) -> String {
        let signal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (plans.first?.planTitle ?? "") : userRequestText
        let spanish = LiviiActionPlanTextExtractor.isLikelySpanish(signal)
        guard let first = plans.first else {
            return spanish
                ? "Livii preparó cambios para tu espacio de trabajo."
                : "Livii prepared workspace changes for your review."
        }
        if spanish {
            return "Preparé \"\(first.planTitle)\" (\(first.summaryLine)). Revísalo abajo y confirma para aplicarlo."
        }
        return "I prepared \"\(first.planTitle)\" (\(first.summaryLine)). Review below and tap Apply when ready."
    }

    /// Builds a short positive status banner label for persisted tasks.
    public static func positiveStatusSummary(for tasks: [LiviiCreatedTaskResult]) -> String {
        guard let first = tasks.first else { return "Livii updated your plan" }
        if tasks.count == 1 { return "Added \"\(first.title)\"" }
        return "Added \(tasks.count) tasks to your plan"
    }
}
