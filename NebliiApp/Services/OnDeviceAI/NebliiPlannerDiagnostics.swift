import Foundation
#if canImport(os)
import os
#endif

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
            do {
                try fileManager.removeItem(at: canonicalURL)
            } catch {
                NebliiLog.warning(
                    category: "NebliiPlannerDiagnostics",
                    "Failed removing invalid model file: \(error.localizedDescription)"
                )
            }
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
            return "Neblii couldn't get started just yet. Please try again."
        case .inferenceTimeout:
            return "Neblii took a little too long to reply. Please try again."
        case .tokenLimitReached:
            return "Neblii's context is full for this chat. Start a new chat or shorten your message."
        case .emptyResponse:
            return "Neblii didn't finish that reply. Please try again."
        case .metalBackendFailed:
            return "Neblii hit a local graphics hiccup. Please try again."
        case .memoryPressure:
            return "Neblii ran low on available memory. Close other apps and try again."
        case .thermalThrottle:
            return "Neblii paused while your iPhone cools down. Try again in a moment."
        case .sessionResetFailed:
            return "Neblii couldn't reset this session cleanly. Please try again."
        case .inferenceFailed:
            return "Neblii lost its train of thought. Please try again."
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
