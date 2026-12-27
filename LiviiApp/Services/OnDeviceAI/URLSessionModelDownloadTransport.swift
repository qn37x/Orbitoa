import Foundation
#if canImport(os)
import os
#endif

/// Transport events emitted during a model transfer.
public enum ModelDownloadEvent: Equatable, Sendable {
    case progress(bytesWritten: Int64, totalBytes: Int64)
    case completed(fileURL: URL)
    case paused(resumeData: Data?)
    case failed(message: String, resumeData: Data?)
}

/// Abstraction over resumable model downloads for deterministic unit testing.
public protocol ModelDownloadTransport: Sendable {
    func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    )
    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void)
    func cancelDownload()
}

/// Coordinates background `URLSession` launch events and active `LiviiModelDownloadManager` refreshes.
@MainActor
public final class BackgroundDownloadSessionCoordinator {
    public static let shared = BackgroundDownloadSessionCoordinator()

    private var pendingCompletionHandlers: [String: () -> Void] = [:]
    private weak var activeManager: LiviiModelDownloadManager?

    public init() {}

    public var pendingHandlerCount: Int { pendingCompletionHandlers.count }

    public func registerManager(_ manager: LiviiModelDownloadManager) { activeManager = manager }

    public func handleEvents(for identifier: String, completionHandler: @escaping () -> Void) {
        pendingCompletionHandlers[identifier] = completionHandler
        URLSessionModelDownloadTransport.sharedBackground.ensureBackgroundSessionAttached()
    }

    public func finishEvents(for identifier: String?) {
        if let identifier {
            pendingCompletionHandlers.removeValue(forKey: identifier)?()
            return
        }
        let handlers = Array(pendingCompletionHandlers.values)
        pendingCompletionHandlers.removeAll()
        handlers.forEach { $0() }
    }

    public func notifyBackgroundTransferUpdated() { activeManager?.refreshState() }
}

private final class SessionDelegateProxy: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    weak var owner: URLSessionModelDownloadTransport?

    init(owner: URLSessionModelDownloadTransport) { self.owner = owner; super.init() }

    func urlSession(
        _ session: URLSession, task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
        completionHandler: @escaping @Sendable (URLRequest?) -> Void
    ) {
        let allowed = owner != nil && request.url?.scheme?.lowercased() == "https"
        completionHandler(allowed ? request : nil)
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        owner?.handleWrite(
            downloadTask: downloadTask, totalBytesWritten: totalBytesWritten,
            totalBytesExpectedToWrite: totalBytesExpectedToWrite
        )
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        owner?.handleFinish(downloadTask: downloadTask, location: location)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        owner?.handleComplete(task: task, error: error)
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        let identifier = session.configuration.identifier
        Task { @MainActor in BackgroundDownloadSessionCoordinator.shared.finishEvents(for: identifier) }
    }
}

/// Production `URLSession` download transport supporting background transfers, HTTPS, and resume data.
public final class URLSessionModelDownloadTransport: NSObject, ModelDownloadTransport, @unchecked Sendable {
    private struct ActiveTransfer {
        let task: URLSessionDownloadTask
        let destinationURL: URL
        let onEvent: @Sendable (ModelDownloadEvent) -> Void
    }

    #if canImport(os)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.livii.app", category: "ModelDownloadTransport"
    )
    #endif

    public static let sharedBackground = URLSessionModelDownloadTransport(
        configuration: makeBackgroundConfiguration(), shouldInvalidateOnDeinit: false
    )

    private let lock = NSLock()
    private let configuration: URLSessionConfiguration
    private let shouldInvalidateOnDeinit: Bool
    private var session: URLSession?
    private var delegateProxy: SessionDelegateProxy?
    private var activeTransfer: ActiveTransfer?

    public static func backgroundSessionIdentifier(
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) -> String {
        let rawID = bundleIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines)
        let bundleID = (rawID?.isEmpty == false) ? (rawID ?? "com.livii.app") : "com.livii.app"
        return "\(bundleID).model-download"
    }

    public static func makeBackgroundConfiguration(
        bundleIdentifier: String? = Bundle.main.bundleIdentifier
    ) -> URLSessionConfiguration {
        let config = URLSessionConfiguration.background(
            withIdentifier: backgroundSessionIdentifier(bundleIdentifier: bundleIdentifier)
        )
        config.isDiscretionary = false
        config.sessionSendsLaunchEvents = true
        config.waitsForConnectivity = true
        config.allowsCellularAccess = true
        return config
    }

    public init(configuration: URLSessionConfiguration? = nil, shouldInvalidateOnDeinit: Bool? = nil) {
        if let configuration {
            self.configuration = (configuration.copy() as? URLSessionConfiguration) ?? configuration
            self.shouldInvalidateOnDeinit = shouldInvalidateOnDeinit ?? true
        } else {
            self.configuration = Self.makeBackgroundConfiguration()
            self.shouldInvalidateOnDeinit = shouldInvalidateOnDeinit ?? false
        }
        super.init()
    }

    deinit { if shouldInvalidateOnDeinit { session?.invalidateAndCancel() } }

    public func ensureBackgroundSessionAttached() {
        lock.withLock { _ = lockedEnsureSession() }
    }

    public func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {
        guard sourceURL.scheme?.lowercased() == "https" else {
            Self.logError("Rejected non-HTTPS download source URL.")
            onEvent(.failed(message: ModelDownloadError.insecureURL.localizedDescription, resumeData: nil)); return
        }
        guard destinationURL.isFileURL, !destinationURL.pathComponents.contains("..") else {
            Self.logError("Rejected invalid destination URL for model download.")
            onEvent(.failed(message: ModelDownloadError.storageUnavailable.localizedDescription, resumeData: nil)); return
        }
        let (previousTask, newTask) = lock.withLock { () -> (URLSessionDownloadTask?, URLSessionDownloadTask?) in
            let previous = activeTransfer?.task
            let currentSession = lockedEnsureSession()
            let task: URLSessionDownloadTask
            if let resumeData, !resumeData.isEmpty {
                guard (try? PropertyListSerialization.propertyList(
                    from: resumeData, options: [], format: nil
                )) is [String: Any] else {
                    activeTransfer = nil; return (previous, nil)
                }
                let candidate = currentSession.downloadTask(withResumeData: resumeData)
                let candidateURLs = [candidate.originalRequest?.url, candidate.currentRequest?.url].compactMap { $0 }
                guard !candidateURLs.isEmpty,
                      candidateURLs.allSatisfy({ $0.scheme?.lowercased() == "https" }) else {
                    candidate.cancel(); activeTransfer = nil; return (previous, nil)
                }
                task = candidate
            } else { task = currentSession.downloadTask(with: sourceURL) }
            activeTransfer = ActiveTransfer(task: task, destinationURL: destinationURL, onEvent: onEvent)
            return (previous, task)
        }
        previousTask?.cancel()
        if let newTask { newTask.resume() } else {
            Self.logError("Rejected resume data lacking a valid HTTPS request URL.")
            onEvent(.failed(message: ModelDownloadError.insecureURL.localizedDescription, resumeData: nil))
        }
    }

    public func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) {
        guard let current = popActiveTransfer() else { completion(nil); return }
        let onEvent = current.onEvent
        current.task.cancel(byProducingResumeData: { resumeData in
            onEvent(.paused(resumeData: resumeData)); completion(resumeData)
        })
    }

    public func cancelDownload() { popActiveTransfer()?.task.cancel() }

    fileprivate func handleWrite(
        downloadTask: URLSessionDownloadTask, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        let current = lock.withLock { activeTransfer?.task === downloadTask ? activeTransfer : nil }
        current?.onEvent(.progress(bytesWritten: totalBytesWritten, totalBytes: totalBytesExpectedToWrite))
    }

    fileprivate func handleFinish(downloadTask: URLSessionDownloadTask, location: URL) {
        let current = popActiveTransfer(matching: downloadTask)
        guard let http = downloadTask.response as? HTTPURLResponse else {
            Self.logError("Download completed without an HTTPURLResponse.")
            Self.reportFailureOrRelaunch(current, error: .invalidHTTPStatus(0)); return
        }
        guard http.url?.scheme?.lowercased() == "https" else {
            Self.logError("Download finished from non-HTTPS response URL.")
            Self.reportFailureOrRelaunch(current, error: .insecureURL); return
        }
        guard (200...299).contains(http.statusCode) else {
            Self.logError("Download failed with HTTP status \(http.statusCode).")
            Self.reportFailureOrRelaunch(current, error: .invalidHTTPStatus(http.statusCode)); return
        }
        let resolvedTier = Self.resolvedBackgroundTier(for: downloadTask)
        let fallbackURL = try? ModelStorageLocator.modelFileURL(tier: resolvedTier)
        guard let destinationURL = current?.destinationURL ?? fallbackURL else {
            Self.logError("Unable to resolve model storage URL in finish delegate.")
            Self.reportFailureOrRelaunch(current, error: .storageUnavailable); return
        }
        do {
            try Self.moveDownloadedFileAtomically(from: location, to: destinationURL)
            if let current { current.onEvent(.completed(fileURL: destinationURL)) } else { Self.notifyBackgroundUpdate() }
        } catch {
            Self.logError("Failed moving downloaded file: \(error.localizedDescription)")
            if let current {
                current.onEvent(.failed(message: error.localizedDescription, resumeData: nil))
            } else { Self.notifyBackgroundUpdate() }
        }
    }

    fileprivate func handleComplete(task: URLSessionTask, error: (any Error)?) {
        guard let error else { return }
        let nsError = error as NSError
        let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data
        Self.logError("Download task failed (\(nsError.domain) \(nsError.code)): \(error.localizedDescription)")
        if let current = popActiveTransfer(matching: task) {
            let message = ModelDownloadError.transferFailed(error.localizedDescription).localizedDescription
            current.onEvent(.failed(message: message, resumeData: resumeData))
        } else if let resumeData, !resumeData.isEmpty {
            let resolvedTier = Self.resolvedBackgroundTier(for: task)
            Self.persistBackgroundResumeData(resumeData, tier: resolvedTier)
            Self.notifyBackgroundUpdate()
        }
    }

    private func popActiveTransfer(matching task: URLSessionTask? = nil) -> ActiveTransfer? {
        lock.withLock {
            guard let transfer = activeTransfer else { return nil }
            if let task, transfer.task !== task { return nil }
            activeTransfer = nil; return transfer
        }
    }

    private func lockedEnsureSession() -> URLSession {
        if let session { return session }
        let proxy = SessionDelegateProxy(owner: self)
        let created = URLSession(configuration: configuration, delegate: proxy, delegateQueue: nil)
        delegateProxy = proxy; session = created
        return created
    }

    private static func reportFailureOrRelaunch(_ current: ActiveTransfer?, error: ModelDownloadError) {
        if let current { current.onEvent(.failed(message: error.localizedDescription, resumeData: nil)) } else {
            notifyBackgroundUpdate()
        }
    }

    private static func notifyBackgroundUpdate() {
        Task { @MainActor in BackgroundDownloadSessionCoordinator.shared.notifyBackgroundTransferUpdated() }
    }

    private static func resolvedBackgroundTier(for task: URLSessionTask) -> LiviiModelTier {
        if let requestURL = task.originalRequest?.url,
           let matched = LiviiModelTier.allCases.first(where: { $0.downloadURL == requestURL }) {
            return matched
        }
        return LiviiModelTierSelector.selectCurrentTier()
    }

    private static func persistBackgroundResumeData(_ data: Data, tier: LiviiModelTier) {
        guard let resumeURL = try? ModelStorageLocator.resumeDataFileURL(tier: tier) else { return }
        do {
            try data.write(to: resumeURL, options: .atomic); try ModelStorageLocator.markExcludedFromBackup(resumeURL)
        } catch { logError("Failed persisting background resume data: \(error.localizedDescription)") }
    }

    private static func logError(_ message: String) {
        #if canImport(os)
        logger.error("\(message, privacy: .public)")
        #endif
    }

    private static func moveDownloadedFileAtomically(from location: URL, to destinationURL: URL) throws {
        let fileManager = FileManager.default
        guard ModelStorageLocator.fileSizeBytes(at: location, fileManager: fileManager) > 0 else {
            throw ModelDownloadError.emptyDownloadedFile
        }
        let parentDirectory = destinationURL.deletingLastPathComponent()
        if !fileManager.fileExists(atPath: parentDirectory.path) {
            try fileManager.createDirectory(at: parentDirectory, withIntermediateDirectories: true)
        }
        try ModelStorageLocator.markExcludedFromBackup(parentDirectory)
        if fileManager.fileExists(atPath: destinationURL.path) {
            _ = try fileManager.replaceItemAt(destinationURL, withItemAt: location)
        } else { try fileManager.moveItem(at: location, to: destinationURL) }
        guard ModelStorageLocator.fileSizeBytes(at: destinationURL, fileManager: fileManager) > 0 else {
            throw ModelDownloadError.emptyDownloadedFile
        }
        try ModelStorageLocator.markExcludedFromBackup(destinationURL)
    }
}
