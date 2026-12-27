import Foundation
#if canImport(os)
import os
#endif

/// Execution backend selected for on-device language and vision pipelines.
public enum NebliiBackendKind: String, Equatable, Sendable {
    case gpu
    case cpu
}

/// Interaction mode selecting system prompt, thinking budget, and guardrails.
public enum NebliiInteractionMode: Equatable, Sendable {
    case quickTask
    case strategicPlan
    case empatheticVoice

    public var enablesThinking: Bool {
        self == .strategicPlan
    }
}

/// Options controlling hardware backend selection, model tier, and token limits.
public struct NebliiBackendSelectionOptions: Equatable, Sendable {
    public let isSimulator: Bool
    public let preferCPUForVision: Bool
    public let forceCPUBackend: Bool
    public let maxNumTokens: Int
    public let cacheDir: String?
    public let enableThinking: Bool
    public let tier: NebliiModelTier

    public init(
        isSimulator: Bool,
        preferCPUForVision: Bool = false,
        forceCPUBackend: Bool = false,
        maxNumTokens: Int = NebliiRuntimeConfiguration.defaultMaxNumTokens,
        cacheDir: String? = nil,
        enableThinking: Bool = false,
        tier: NebliiModelTier = .compact2B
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
public struct NebliiRuntimeConfiguration: Equatable, Sendable {
    public static let defaultMaxNumTokens: Int = 2048
    public static let maximumSafeNumTokens: Int = 4096
    public static let engineCacheDirectoryName = "NebliiEngineCache"

    public let modelPath: String
    public let modelIdentifier: String
    public let tier: NebliiModelTier
    public let modelDescriptor: NebliiModelDescriptor
    public let backend: NebliiBackendKind
    public let visionBackend: NebliiBackendKind
    public let maxNumTokens: Int
    public let cacheDir: String
    public let enableThinking: Bool

    public init(
        modelPath: String,
        modelIdentifier: String? = nil,
        tier: NebliiModelTier = .compact2B,
        modelDescriptor: NebliiModelDescriptor? = nil,
        backend: NebliiBackendKind,
        visionBackend: NebliiBackendKind,
        maxNumTokens: Int = NebliiRuntimeConfiguration.defaultMaxNumTokens,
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
            NebliiEngineDiagnostics.logEngineFailure(stage: "cacheDir", configuration: nil, error: error)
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
            NebliiLog.warning(
                category: "NebliiPlannerConfiguration",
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
        tier: NebliiModelTier = .compact2B
    ) -> NebliiRuntimeConfiguration {
        let options = NebliiBackendSelectionOptions(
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
        options: NebliiBackendSelectionOptions
    ) -> NebliiRuntimeConfiguration {
        if options.isSimulator || options.forceCPUBackend {
            return NebliiRuntimeConfiguration(
                modelPath: modelPath,
                tier: options.tier,
                backend: .cpu,
                visionBackend: .cpu,
                maxNumTokens: options.maxNumTokens,
                cacheDir: options.cacheDir,
                enableThinking: options.enableThinking
            )
        }
        return NebliiRuntimeConfiguration(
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

/// Device RAM, safe headroom, simulator probe, and resolved on-device model tier.
public struct NebliiDeviceCapabilities: Equatable, Sendable {
    public static let minimumRecommendedRAMBytes: UInt64 = 6 * 1024 * 1024 * 1024

    public let physicalMemoryBytes: UInt64
    public let availableMemoryBytes: UInt64?
    public let isSimulator: Bool
    public let selectedTier: NebliiModelTier

    public init(
        physicalMemoryBytes: UInt64,
        availableMemoryBytes: UInt64? = nil,
        isSimulator: Bool
    ) {
        self.physicalMemoryBytes = physicalMemoryBytes
        self.availableMemoryBytes = availableMemoryBytes
        self.isSimulator = isSimulator
        self.selectedTier = NebliiModelTierSelector.selectTier(
            physicalMemoryBytes: physicalMemoryBytes,
            availableMemoryBytes: availableMemoryBytes
        )
    }

    public var physicalMemoryGB: Double { Double(physicalMemoryBytes) / Double(1024 * 1024 * 1024) }
    public var isBelowRecommendedRAM: Bool { physicalMemoryBytes < Self.minimumRecommendedRAMBytes }

    /// User-facing mode label (`"Standard mode"` or `"Advanced mode"`), never exposing internal model names.
    public var userFacingModeLabel: String { selectedTier.userFacingModeLabel }

    public var ramWarningMessage: String? {
        guard isBelowRecommendedRAM else { return nil }
        let formattedGB = String(format: "%.1f", locale: Locale(identifier: "en_US_POSIX"), physicalMemoryGB)
        return "This device has \(formattedGB) GB of memory. Neblii works best with at least 6.0 GB."
    }

    public static var current: NebliiDeviceCapabilities {
        #if targetEnvironment(simulator)
        let runningInSimulator = true
        #else
        let runningInSimulator = false
        #endif
        return NebliiDeviceCapabilities(
            physicalMemoryBytes: ProcessInfo.processInfo.physicalMemory,
            availableMemoryBytes: NebliiModelTierSelector.currentAvailableMemoryBytes(),
            isSimulator: runningInSimulator
        )
    }
}

/// Ordered multimodal content unit sent to the inference runtime (text and images only).
public enum NebliiMessagePart: Equatable, Sendable {
    case image(Data)
    case text(String)
}

/// Multimodal user turn enforcing `[image..., text]` ordering (up to 12 images; zero audio clips).
public struct NebliiMultimodalRequest: Equatable, Sendable {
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
    public func orderedParts() -> [NebliiMessagePart] {
        let imageParts = images.filter { !$0.isEmpty }.map { NebliiMessagePart.image($0) }
        let trimmedText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if imageParts.isEmpty && trimmedText.isEmpty { return [] }

        var parts: [NebliiMessagePart] = []
        parts.reserveCapacity(imageParts.count + 1)
        parts.append(contentsOf: imageParts)
        parts.append(.text(trimmedText.isEmpty ? defaultMediaPrompt : trimmedText))
        return parts
    }
}

/// Response metadata returned by `NebliiPlannerEngine` after a turn completes.
public struct NebliiInferenceResponse: Equatable, Sendable {
    public let replyText: String
    public let usedCPUFallbackForVision: Bool
    public let usedCPUBackendFallback: Bool
    public let wasInterruptedByMemoryWarning: Bool
    public let createdTasks: [NebliiCreatedTaskResult]
    public let proposedPlans: [NebliiProposedActionPlan]
    public let proposedWorkspacePlans: [NebliiProposedWorkspacePlan]
    public let usedThinkingMode: Bool

    public init(
        replyText: String,
        usedCPUFallbackForVision: Bool = false,
        usedCPUBackendFallback: Bool = false,
        wasInterruptedByMemoryWarning: Bool = false,
        createdTasks: [NebliiCreatedTaskResult] = [],
        proposedPlans: [NebliiProposedActionPlan] = [],
        proposedWorkspacePlans: [NebliiProposedWorkspacePlan] = [],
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
        let trimmed = NebliiThoughtSanitizer.stripThoughtBlocks(from: text)
        if trimmed.isEmpty { return true }
        let lowered = trimmed.lowercased()
        let rawPrefixes = [
            "{", "[", "```json", "<tool_call", "<|call:", "call:default_api",
            "call:create_task", "call:add_subtasks_to_task", "call:list_today_tasks", "call:create_action_plan",
            "call:get_workspace_snapshot", "call:propose_workspace_changes"
        ]
        return rawPrefixes.contains { lowered.hasPrefix($0) }
    }

    /// Builds a concise preview confirmation message for structured plans awaiting user approval.
    public static func planPreviewConfirmationText(
        for plans: [NebliiProposedActionPlan],
        userRequestText: String = ""
    ) -> String {
        let signal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (plans.first?.planTitle ?? "") : userRequestText
        let spanish = NebliiActionPlanTextExtractor.isLikelySpanish(signal)
        guard let first = plans.first else {
            return spanish
                ? "Neblii preparó un plan estructurado para que lo revises."
                : "Neblii prepared a structured plan for your review."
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
        for tasks: [NebliiCreatedTaskResult],
        userRequestText: String = ""
    ) -> String {
        let signal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? tasks.map(\.title).joined(separator: " ") : userRequestText
        let spanish = NebliiActionPlanTextExtractor.isLikelySpanish(signal)
        guard let first = tasks.first else {
            return spanish ? "Neblii actualizó tus tareas." : "Neblii updated your tasks."
        }
        if spanish {
            if tasks.count == 1 {
                return "Neblii agregó \(first.emoji) \"\(first.title)\" a tu plan."
            }
            let titles = tasks.prefix(3).map { "\"\($0.title)\"" }.joined(separator: ", ")
            let extra = tasks.count > 3 ? " y \(tasks.count - 3) más" : ""
            return "Neblii agregó \(tasks.count) tareas a tu plan: \(titles)\(extra)."
        }
        if tasks.count == 1 {
            return "Neblii added \(first.emoji) \"\(first.title)\" to your plan."
        }
        let titles = tasks.prefix(3).map { "\"\($0.title)\"" }.joined(separator: ", ")
        let extra = tasks.count > 3 ? " and \(tasks.count - 3) more" : ""
        return "Neblii added \(tasks.count) tasks to your plan: \(titles)\(extra)."
    }

    /// Builds a concise preview confirmation message for workspace change batches awaiting user approval.
    public static func workspaceChangesConfirmationText(
        for plans: [NebliiProposedWorkspacePlan],
        userRequestText: String = ""
    ) -> String {
        let signal = userRequestText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (plans.first?.planTitle ?? "") : userRequestText
        let spanish = NebliiActionPlanTextExtractor.isLikelySpanish(signal)
        guard let first = plans.first else {
            return spanish
                ? "Neblii preparó cambios para tu espacio de trabajo."
                : "Neblii prepared workspace changes for your review."
        }
        if spanish {
            return "Preparé \"\(first.planTitle)\" (\(first.summaryLine)). Revísalo abajo y confirma para aplicarlo."
        }
        return "I prepared \"\(first.planTitle)\" (\(first.summaryLine)). Review below and tap Apply when ready."
    }

    /// Builds a short positive status banner label for persisted tasks.
    public static func positiveStatusSummary(for tasks: [NebliiCreatedTaskResult]) -> String {
        guard let first = tasks.first else { return "Neblii updated your plan" }
        if tasks.count == 1 { return "Added \"\(first.title)\"" }
        return "Added \(tasks.count) tasks to your plan"
    }
}
