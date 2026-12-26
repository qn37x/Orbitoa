import Foundation
import Observation

@testable import NebliiApp

/// Thread-safe mock `OnboardingNotificationClient` for deterministic XCTest execution.
final class MockOnboardingNotificationClient: OnboardingNotificationClient, @unchecked Sendable {
    private let lock = NSLock()
    private var status: OnboardingNotificationStatus
    private let shouldGrant: Bool
    private let errorToThrow: Error?
    private var calls: Int = 0

    var requestCallCount: Int {
        lock.withLock { calls }
    }

    init(
        initialStatus: OnboardingNotificationStatus = .notDetermined,
        shouldGrant: Bool = true,
        errorToThrow: Error? = nil
    ) {
        self.status = initialStatus
        self.shouldGrant = shouldGrant
        self.errorToThrow = errorToThrow
    }

    func currentAuthorizationStatus() async -> OnboardingNotificationStatus {
        lock.withLock { status }
    }

    func requestAuthorization() async throws -> Bool {
        let error = lock.withLock { () -> Error? in
            calls += 1
            return errorToThrow
        }
        if let error {
            throw error
        }
        let granted = shouldGrant
        lock.withLock {
            status = granted ? .authorized : .denied
        }
        return granted
    }
}

/// Deterministic mock voice capture client for unit tests.
struct MockTaskVoiceCaptureClient: TaskVoiceCaptureClient, Equatable, Sendable {
    let isAuthorized: Bool
    let sampleTranscript: String
    let partialTranscripts: [String]
    let failureMessage: String?

    init(
        isAuthorized: Bool = true,
        sampleTranscript: String = "Do laundry for 45 minutes in the evening",
        partialTranscripts: [String] = [],
        failureMessage: String? = nil
    ) {
        self.isAuthorized = isAuthorized
        self.sampleTranscript = sampleTranscript
        self.partialTranscripts = partialTranscripts
        self.failureMessage = failureMessage
    }

    func requestAuthorization() async -> Bool {
        isAuthorized
    }

    func captureSampleTranscript() async throws -> String {
        guard isAuthorized else {
            throw TaskVoiceCaptureError.notAuthorized
        }
        if let failureMessage {
            throw TaskVoiceCaptureError.captureFailed(failureMessage)
        }
        return sampleTranscript
    }

    func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        guard isAuthorized else {
            throw TaskVoiceCaptureError.notAuthorized
        }
        if let failureMessage {
            throw TaskVoiceCaptureError.captureFailed(failureMessage)
        }
        for partial in partialTranscripts {
            try Task.checkCancellation()
            onPartialTranscript(partial)
        }
        onPartialTranscript(sampleTranscript)
        return sampleTranscript
    }
}

/// Deterministic mock speech responder for unit tests.
@Observable
@MainActor
final class MockNebliiVoiceSpeechResponder: NebliiVoiceSpeechResponding {
    private(set) var isSpeaking = false
    private(set) var spokenUtterances: [(text: String, localeIdentifier: String)] = []
    private(set) var stopCallCount = 0

    init() {}

    func speak(_ text: String, localeIdentifier: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { stopSpeaking(); return }
        spokenUtterances.append((text: trimmed, localeIdentifier: localeIdentifier))
        isSpeaking = true
    }

    func stopSpeaking() {
        stopCallCount += 1
        isSpeaking = false
    }

    func finishSpeaking() {
        isSpeaking = false
    }
}
