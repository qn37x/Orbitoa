import Foundation

/// Classifies raw on-device runtime exceptions into granular `NebliiPlannerEngineError` cases
/// so user-facing copy stays friendly while still pinpointing the failure mode for diagnostics.
public enum NebliiInferenceFailureClassifier: Sendable {
    private static let memoryKeywords = [
        "out of memory", "oom", "memory warning", "memory limit",
        "bad_alloc", "allocation failed", "jetsam", "insufficient memory"
    ]
    private static let timeoutKeywords = [
        "timeout", "timed out", "deadline", "deadline_exceeded", "time limit"
    ]
    private static let tokenLimitKeywords = [
        "max_tokens", "max tokens", "token limit", "context length",
        "context window", "kv cache", "kv_cache", "exceeds max",
        "too many tokens", "input too long", "resource_exhausted"
    ]
    private static let emptyResponseKeywords = [
        "empty response", "empty output", "no output", "no tokens",
        "zero tokens", "blank response", "thought stream ended"
    ]
    private static let thermalKeywords = [
        "thermal", "overheat", "temperature", "too hot"
    ]
    private static let metalKeywords = [
        "metal", "mtl", "gpu", "command buffer", "shader",
        "mps", "opencl", "delegate", "vulkan"
    ]
    private static let sessionResetKeywords = [
        "reset conversation", "session closed", "invalid session", "conversation closed"
    ]

    /// Maps an arbitrary runtime error and device state into a specific `NebliiPlannerEngineError`.
    public static func classify(
        _ error: Error,
        wasInterruptedByMemoryWarning: Bool = false,
        thermalState: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState,
        isSessionReset: Bool = false
    ) -> NebliiPlannerEngineError {
        if let engineError = error as? NebliiPlannerEngineError {
            return engineError
        }

        let detail = error.localizedDescription
        let combined = "\(detail) \(String(describing: error))".lowercased()
        let statusCode = NebliiEngineDiagnostics.extractStatusCode(from: error)

        if wasInterruptedByMemoryWarning
            || statusCode == 12
            || matches(combined, keywords: memoryKeywords) {
            return .memoryPressure(detail)
        }

        if isTimeoutError(error, combined: combined, statusCode: statusCode) {
            return .inferenceTimeout(detail)
        }

        if statusCode == 8 || matches(combined, keywords: tokenLimitKeywords) {
            return .tokenLimitReached(detail)
        }

        if matches(combined, keywords: emptyResponseKeywords) {
            return .emptyResponse(detail)
        }

        if thermalState == .critical || matches(combined, keywords: thermalKeywords) {
            return .thermalThrottle(detail)
        }

        if statusCode == -13 || matches(combined, keywords: metalKeywords) {
            return .metalBackendFailed(detail)
        }

        if isSessionReset || matches(combined, keywords: sessionResetKeywords) {
            return .sessionResetFailed(detail)
        }

        return .inferenceFailed(detail)
    }

    /// Returns true when a non-empty raw reply produced zero visible text after stripping thought blocks
    /// (including truncated replies that never closed an opening `<think>` or `<thought>` tag).
    public static func isEmptyAfterStrippingThoughts(_ rawReply: String) -> Bool {
        let trimmedRaw = rawReply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedRaw.isEmpty else { return false }
        let stripped = NebliiThoughtSanitizer.stripThoughtBlocks(from: rawReply)
        if stripped.isEmpty { return true }
        let lowered = stripped.lowercased()
        return lowered.hasPrefix("<think>") || lowered.hasPrefix("<thought>") || lowered.hasPrefix("<|thought|>")
    }

    /// Throws `.emptyResponse` when `rawReply` only contained stripped thought tokens and no task/plan mutations occurred.
    public static func validateVisibleReply(
        _ rawReply: String,
        createdCount: Int,
        plansCount: Int,
        workspacePlansCount: Int = 0
    ) throws {
        guard createdCount == 0, plansCount == 0, workspacePlansCount == 0,
              isEmptyAfterStrippingThoughts(rawReply) else { return }
        throw NebliiPlannerEngineError.emptyResponse("Thought stream ended without a visible reply")
    }

    private static func isTimeoutError(_ error: Error, combined: String, statusCode: Int?) -> Bool {
        if let urlError = error as? URLError, urlError.code == .timedOut {
            return true
        }
        if let posixError = error as? POSIXError, posixError.code == .ETIMEDOUT {
            return true
        }
        return statusCode == 4 || matches(combined, keywords: timeoutKeywords)
    }

    private static func matches(_ text: String, keywords: [String]) -> Bool {
        keywords.contains { text.contains($0) }
    }
}
