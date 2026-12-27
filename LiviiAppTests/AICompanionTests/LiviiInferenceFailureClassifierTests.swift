import Foundation
import XCTest

@testable import LiviiApp

final class LiviiInferenceFailureClassifierTests: XCTestCase {
    private enum StubRuntimeError: Error, LocalizedError {
        case custom(String)

        var errorDescription: String? {
            switch self {
            case .custom(let message): return message
            }
        }
    }

    func testClassifiesTimeoutErrors() {
        let deadline = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Inference failed: DEADLINE_EXCEEDED (status 4)"),
            thermalState: .nominal
        )
        let urlTimeout = LiviiInferenceFailureClassifier.classify(
            URLError(.timedOut),
            thermalState: .nominal
        )
        guard case .inferenceTimeout = deadline, case .inferenceTimeout = urlTimeout else {
            return XCTFail("Expected inferenceTimeout, got \(deadline) and \(urlTimeout)")
        }
    }

    func testClassifiesTokenLimitAndEmptyResponseErrors() {
        let tokenLimit = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("KV cache full: exceeds max_tokens limit (status 8)"),
            thermalState: .nominal
        )
        let emptyOutput = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Engine returned empty output with zero tokens"),
            thermalState: .nominal
        )
        guard case .tokenLimitReached = tokenLimit else {
            return XCTFail("Expected tokenLimitReached, got \(tokenLimit)")
        }
        guard case .emptyResponse = emptyOutput else {
            return XCTFail("Expected emptyResponse, got \(emptyOutput)")
        }
        XCTAssertTrue(
            LiviiInferenceFailureClassifier.isEmptyAfterStrippingThoughts("<think>drafting strategy...")
        )
        XCTAssertTrue(
            LiviiInferenceFailureClassifier.isEmptyAfterStrippingThoughts("<thought>drafting strategy...")
        )
        XCTAssertFalse(
            LiviiInferenceFailureClassifier.isEmptyAfterStrippingThoughts("   \n ")
        )
    }

    func testClassifiesMetalMemoryThermalAndSessionResetErrors() {
        let metal = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("MTLCommandBuffer failed on GPU delegate (status -13)"),
            thermalState: .nominal
        )
        let memory = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Generic abort"),
            wasInterruptedByMemoryWarning: true,
            thermalState: .nominal
        )
        let thermal = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Unknown failure"),
            thermalState: .critical
        )
        let reset = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Unknown reset failure"),
            thermalState: .nominal,
            isSessionReset: true
        )
        let fallback = LiviiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Unexpected decode state"),
            thermalState: .nominal
        )

        guard case .metalBackendFailed = metal else { return XCTFail("Expected metalBackendFailed") }
        guard case .memoryPressure = memory else { return XCTFail("Expected memoryPressure") }
        guard case .thermalThrottle = thermal else { return XCTFail("Expected thermalThrottle") }
        guard case .sessionResetFailed = reset else { return XCTFail("Expected sessionResetFailed") }
        guard case .inferenceFailed = fallback else { return XCTFail("Expected inferenceFailed") }
    }
}
