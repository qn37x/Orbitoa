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
    public let backend: NebliiBackendKind
    public let visionBackend: NebliiBackendKind
    public let maxNumTokens: Int
    public let cacheDir: String
    public let enableThinking: Bool

    public init(
        modelPath: String,
        modelIdentifier: String? = nil,
        tier: NebliiModelTier = .compact2B,
        backend: NebliiBackendKind,
        visionBackend: NebliiBackendKind,
        maxNumTokens: Int = NebliiRuntimeConfiguration.defaultMaxNumTokens,
        cacheDir: String? = nil,
        enableThinking: Bool = false
    ) {
        self.modelPath = modelPath
        self.modelIdentifier = modelIdentifier ?? tier.huggingFaceRepo
        self.tier = tier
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
        try? fileManager.createDirectory(at: cacheURL, withIntermediateDirectories: true)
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

    /// User-facing mode label (`"Modo estándar"` or `"Modo avanzado"`), never exposing internal model names.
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
            "Analiza este contenido y organiza las tareas usando las herramientas disponibles."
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
    public let usedThinkingMode: Bool

    public init(
        replyText: String,
        usedCPUFallbackForVision: Bool = false,
        usedCPUBackendFallback: Bool = false,
        wasInterruptedByMemoryWarning: Bool = false,
        createdTasks: [NebliiCreatedTaskResult] = [],
        proposedPlans: [NebliiProposedActionPlan] = [],
        usedThinkingMode: Bool = false
    ) {
        self.replyText = replyText
        self.usedCPUFallbackForVision = usedCPUFallbackForVision
        self.usedCPUBackendFallback = usedCPUBackendFallback
        self.wasInterruptedByMemoryWarning = wasInterruptedByMemoryWarning
        self.createdTasks = createdTasks
        self.proposedPlans = proposedPlans
        self.usedThinkingMode = usedThinkingMode
    }

    /// Detects blank or raw tool-call/JSON replies that should be replaced with clean user confirmation.
    public static func isDegradedReply(_ text: String) -> Bool {
        let trimmed = NebliiThoughtSanitizer.stripThoughtBlocks(from: text)
        if trimmed.isEmpty { return true }
        let lowered = trimmed.lowercased()
        let rawPrefixes = [
            "{", "[", "```json", "<tool_call", "<|call:", "call:default_api",
            "call:create_task", "call:add_subtasks_to_task", "call:list_today_tasks", "call:create_action_plan"
        ]
        return rawPrefixes.contains { lowered.hasPrefix($0) }
    }

    /// Builds a concise preview confirmation message for structured plans awaiting user approval.
    public static func planPreviewConfirmationText(for plans: [NebliiProposedActionPlan]) -> String {
        guard let first = plans.first else { return "Neblii prepared a structured plan for your review." }
        let taskCount = plans.reduce(0) { $0 + $1.tasks.count }
        let subCount = plans.reduce(0) { $0 + $1.totalSubtaskCount }
        return "Organicé \"\(first.planTitle)\" en \(taskCount) tareas principales y \(subCount) subtareas. "
            + "Revísalo abajo y confirma cuando quieras agregarlo."
    }

    /// Builds a concise, positive confirmation message listing tasks persisted during the turn.
    public static func positiveConfirmationText(for tasks: [NebliiCreatedTaskResult]) -> String {
        guard let first = tasks.first else { return "Neblii updated your tasks." }
        if tasks.count == 1 {
            return "Neblii added \(first.emoji) \"\(first.title)\" to your plan."
        }
        let titles = tasks.prefix(3).map { "\"\($0.title)\"" }.joined(separator: ", ")
        let extra = tasks.count > 3 ? " and \(tasks.count - 3) more" : ""
        return "Neblii added \(tasks.count) tasks to your plan: \(titles)\(extra)."
    }

    /// Builds a short positive status banner label for persisted tasks.
    public static func positiveStatusSummary(for tasks: [NebliiCreatedTaskResult]) -> String {
        guard let first = tasks.first else { return "Neblii updated your plan" }
        if tasks.count == 1 { return "Added \"\(first.title)\"" }
        return "Added \(tasks.count) tasks to your plan"
    }
}

/// Validates local model files or MLX directories before engine initialization and clears corrupted artifacts.
public enum NebliiModelFileValidator: Sendable {
    public static let defaultMinimumValidBytes: Int64 = 100_000_000
    public static let supportedExtensions: Set<String> = ["safetensors", "bin", "mlx"]
    private static let invalidHeaderPrefixes = ["<!doctype", "<html", "<?xml", "{\"error\""]

    /// Verifies `modelURL` points to a readable, valid model file or MLX bundle directory, deleting corrupted items.
    public static func validatedCanonicalPath(
        for modelURL: URL,
        minimumBytes: Int64 = defaultMinimumValidBytes,
        fileManager: FileManager = .default
    ) throws -> String {
        guard modelURL.isFileURL else {
            throw NebliiPlannerEngineError.modelFileMissing(modelURL.absoluteString)
        }
        let canonicalURL = modelURL.standardizedFileURL.resolvingSymlinksInPath()
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: canonicalURL.path, isDirectory: &isDir) else {
            throw NebliiPlannerEngineError.modelFileMissing(modelURL.path)
        }
        if isDir.boolValue {
            let weightsURL = canonicalURL.appendingPathComponent("model.safetensors", isDirectory: false)
            guard fileManager.fileExists(atPath: weightsURL.path) else {
                throw NebliiPlannerEngineError.modelFileCorrupted(canonicalURL.path)
            }
            _ = try validateSingleFile(weightsURL, minimumBytes: minimumBytes, fileManager: fileManager)
            return canonicalURL.path
        }
        return try validateSingleFile(canonicalURL, minimumBytes: minimumBytes, fileManager: fileManager)
    }

    private static func validateSingleFile(
        _ canonicalURL: URL,
        minimumBytes: Int64,
        fileManager: FileManager
    ) throws -> String {
        let ext = canonicalURL.pathExtension.lowercased()
        let attributes = try? fileManager.attributesOfItem(atPath: canonicalURL.path)
        let fileSize = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
        let hasValidExt = supportedExtensions.contains(ext)
        let isReadable = fileManager.isReadableFile(atPath: canonicalURL.path)
        if !hasValidExt || !isReadable || fileSize <= 0 || fileSize < max(1, minimumBytes)
            || hasInvalidHeader(at: canonicalURL) {
            try? fileManager.removeItem(at: canonicalURL)
            throw NebliiPlannerEngineError.modelFileCorrupted(canonicalURL.path)
        }
        return canonicalURL.path
    }

    private static func hasInvalidHeader(at url: URL) -> Bool {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return true }
        defer { try? handle.close() }
        guard let prefix = try? handle.read(upToCount: 64), !prefix.isEmpty else { return true }
        guard let text = String(data: prefix, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return false
        }
        return invalidHeaderPrefixes.contains { text.hasPrefix($0) }
    }
}

/// Errors thrown by `NebliiPlannerEngine` during model validation, setup, or inference.
public enum NebliiPlannerEngineError: Error, LocalizedError, Equatable, Sendable {
    case modelFileMissing(String)
    case modelFileCorrupted(String)
    case emptyRequest
    case runtimeUnavailable
    case initializationFailed(String)
    case inferenceTimeout(String)
    case tokenLimitReached(String)
    case emptyResponse(String)
    case metalBackendFailed(String)
    case memoryPressure(String)
    case thermalThrottle(String)
    case sessionResetFailed(String)
    case inferenceFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelFileMissing:
            return "Neblii needs to finish setup before waking up. Tap Download above to get started."
        case .modelFileCorrupted:
            return "Neblii's local files were incomplete and have been cleared. Please download again."
        case .emptyRequest:
            return "Share a note or photo so Neblii can help organize your day."
        case .runtimeUnavailable:
            return "Neblii isn't available on this device right now."
        case .initializationFailed:
            return "Neblii couldn't wake up on the launchpad. Please try again."
        case .inferenceTimeout:
            return "Neblii drifted past its response window. Please try again."
        case .tokenLimitReached:
            return "Neblii's context is full for this chat. Start a new chat or shorten your message."
        case .emptyResponse:
            return "Neblii returned an empty signal. Please try again."
        case .metalBackendFailed:
            return "Neblii hit a local graphics hiccup. Please try again."
        case .memoryPressure:
            return "Neblii ran low on available memory. Close other apps and try again."
        case .thermalThrottle:
            return "Neblii paused while your iPhone cools down. Try again in a moment."
        case .sessionResetFailed:
            return "Neblii couldn't reset this session cleanly. Please try again."
        case .inferenceFailed:
            return "Neblii drifted off course mid-thought. Please try again."
        }
    }
}

/// Structured diagnostic logger extracting status codes and backend context for engine failures.
public enum NebliiEngineDiagnostics: Sendable {
    #if canImport(os)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.neblii.app", category: "NebliiEngine"
    )
    #endif

    /// Extracts a numeric status code from `"status <number>"` text or falls back to non-zero `NSError.code`.
    public static func extractStatusCode(from error: Error) -> Int? {
        for text in [error.localizedDescription, String(describing: error)] {
            if let status = parseStatusCode(in: text) { return status }
        }
        let nsErrorCode = (error as NSError).code
        return nsErrorCode != 0 ? nsErrorCode : nil
    }

    /// Logs technical engine failure metadata via `os.Logger` for device diagnostics.
    public static func logEngineFailure(
        stage: String, configuration: NebliiRuntimeConfiguration?, error: Error
    ) {
        let statusText = extractStatusCode(from: error).map { String($0) } ?? "none"
        let backend = configuration?.backend.rawValue ?? "none"
        let vision = configuration?.visionBackend.rawValue ?? "none"
        let tier = configuration?.tier.rawValue ?? "none"
        let maxTokens = configuration.map { String($0.maxNumTokens) } ?? "none"
        let cacheDir = configuration?.cacheDir ?? "none"
        let details =
            "stage=\(stage) status=\(statusText) tier=\(tier) backend=\(backend) vision=\(vision) "
            + "maxNumTokens=\(maxTokens) cacheDir=\(cacheDir) "
            + "localized=\(error.localizedDescription) raw=\(String(describing: error))"
        #if canImport(os)
        logger.error("NebliiEngine failure: \(details, privacy: .public)")
        #else
        _ = details
        #endif
    }

    private static func parseStatusCode(in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: #"(?i)\bstatus\s*[:=]?\s*(-?\d+)"#) else {
            return nil
        }
        let range = NSRange(text.startIndex ..< text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return Int(text[valueRange])
    }
}
