import Foundation
import XCTest

@testable import NebliiApp

final class NebliiInferenceFailureClassifierTests: XCTestCase {
    private enum StubRuntimeError: Error, LocalizedError {
        case custom(String)

        var errorDescription: String? {
            switch self {
            case .custom(let message): return message
            }
        }
    }

    func testClassifiesTimeoutErrors() {
        let deadline = NebliiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Inference failed: DEADLINE_EXCEEDED (status 4)"),
            thermalState: .nominal
        )
        let urlTimeout = NebliiInferenceFailureClassifier.classify(
            URLError(.timedOut),
            thermalState: .nominal
        )
        guard case .inferenceTimeout = deadline, case .inferenceTimeout = urlTimeout else {
            return XCTFail("Expected inferenceTimeout, got \(deadline) and \(urlTimeout)")
        }
    }

    func testClassifiesTokenLimitAndEmptyResponseErrors() {
        let tokenLimit = NebliiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("KV cache full: exceeds max_tokens limit (status 8)"),
            thermalState: .nominal
        )
        let emptyOutput = NebliiInferenceFailureClassifier.classify(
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
            NebliiInferenceFailureClassifier.isEmptyAfterStrippingThoughts("<think>drafting strategy...")
        )
        XCTAssertTrue(
            NebliiInferenceFailureClassifier.isEmptyAfterStrippingThoughts("<thought>drafting strategy...")
        )
        XCTAssertFalse(
            NebliiInferenceFailureClassifier.isEmptyAfterStrippingThoughts("   \n ")
        )
    }

    func testClassifiesMetalMemoryThermalAndSessionResetErrors() {
        let metal = NebliiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("MTLCommandBuffer failed on GPU delegate (status -13)"),
            thermalState: .nominal
        )
        let memory = NebliiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Generic abort"),
            wasInterruptedByMemoryWarning: true,
            thermalState: .nominal
        )
        let thermal = NebliiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Unknown failure"),
            thermalState: .critical
        )
        let reset = NebliiInferenceFailureClassifier.classify(
            StubRuntimeError.custom("Unknown reset failure"),
            thermalState: .nominal,
            isSessionReset: true
        )
        let fallback = NebliiInferenceFailureClassifier.classify(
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
