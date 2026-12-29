import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Main-actor helper wrapping an async inference turn in an iOS `UIBackgroundTaskIdentifier`
/// without mutable local captures across `@Sendable` expiration callbacks.
@MainActor
final class LiviiBackgroundTaskGuard {
    #if canImport(UIKit)
    private var identifier: UIBackgroundTaskIdentifier = .invalid
    #endif

    static func run(
        name: String,
        onExpire: @escaping @MainActor @Sendable () -> Void,
        operation: () async -> Void
    ) async {
        let guardBox = LiviiBackgroundTaskGuard()
        guardBox.begin(name: name, onExpire: onExpire)
        defer { guardBox.end() }
        await operation()
    }

    private func begin(name: String, onExpire: @escaping @MainActor @Sendable () -> Void) {
        #if canImport(UIKit)
        identifier = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            Task { @MainActor in
                onExpire()
                self?.end()
            }
        }
        #else
        _ = (name, onExpire)
        #endif
    }

    private func end() {
        #if canImport(UIKit)
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
        #endif
    }
}

/// Suspends GPU-backed inference loops while the iOS app is backgrounded so Metal never crashes,
/// resuming automatically the moment the user returns to the foreground.
final class LiviiForegroundExecutionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isBackgrounded = false
    private var waiters: [UUID: CheckedContinuation<Void, Error>] = [:]
    private var tokens: [NSObjectProtocol] = []

    init() {
        #if canImport(UIKit)
        let center = NotificationCenter.default
        let bgToken = center.addObserver(
            forName: UIApplication.didEnterBackgroundNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.setBackgrounded(true)
        }
        let fgToken = center.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.setBackgrounded(false)
        }
        let activeToken = center.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.setBackgrounded(false)
        }
        tokens = [bgToken, fgToken, activeToken]
        #endif
    }

    deinit {
        invalidate()
    }

    func invalidate() {
        let removedTokens: [NSObjectProtocol] = lock.withLock {
            let current = tokens
            tokens = []
            return current
        }
        for token in removedTokens {
            NotificationCenter.default.removeObserver(token)
        }
        resumeAllWaiters(with: .failure(CancellationError()))
    }

    func waitUntilForeground() async throws {
        try Task.checkCancellation()
        let currentlyBackgrounded = lock.withLock { isBackgrounded }
        guard currentlyBackgrounded else { return }

        let waiterID = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                lock.lock()
                if !isBackgrounded {
                    lock.unlock()
                    continuation.resume(returning: ())
                    return
                }
                if Task.isCancelled {
                    lock.unlock()
                    continuation.resume(throwing: CancellationError())
                    return
                }
                waiters[waiterID] = continuation
                lock.unlock()
            }
        } onCancel: { [weak self] in
            self?.cancelWaiter(id: waiterID)
        }
    }

    private func setBackgrounded(_ backgrounded: Bool) {
        lock.withLock { isBackgrounded = backgrounded }
        if !backgrounded {
            resumeAllWaiters(with: .success(()))
        }
    }

    private func cancelWaiter(id: UUID) {
        let continuation: CheckedContinuation<Void, Error>? = lock.withLock {
            waiters.removeValue(forKey: id)
        }
        continuation?.resume(throwing: CancellationError())
    }

    private func resumeAllWaiters(with result: Result<Void, Error>) {
        let pending: [CheckedContinuation<Void, Error>] = lock.withLock {
            let values = Array(waiters.values)
            waiters.removeAll()
            return values
        }
        for continuation in pending {
            continuation.resume(with: result)
        }
    }
}
