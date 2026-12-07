import Foundation
import Observation

/// Specification and Hugging Face download source for the Gemma 4 LiteRT-LM model.
public enum GemmaModelSpec: Sendable {
    public static let modelFileName = "gemma-4-E2B-it.litertlm"
    public static let resumeFileName = "gemma-4-E2B-it.litertlm.resume"
    public static let modelsDirectoryName = "LiteRTModels"
    public static let huggingFaceRepo = "litert-community/gemma-4-E2B-it-litert-lm"
    public static let expectedApproximateBytes: Int64 = 2_600_000_000

    public static let downloadURL: URL = {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "huggingface.co"
        components.path = "/\(huggingFaceRepo)/resolve/main/\(modelFileName)"
        return components.url ?? URL(fileURLWithPath: "/")
    }()
}

/// Lifecycle state for the on-device model download.
public enum ModelDownloadState: Equatable, Sendable {
    case notDownloaded
    case downloading(progress: Double, bytesWritten: Int64, totalBytes: Int64)
    case paused(progress: Double)
    case ready(modelURL: URL)
    case failed(String)

    public var progress: Double {
        switch self {
        case .notDownloaded, .failed: 0.0
        case .downloading(let progress, _, _): progress
        case .paused(let progress): progress
        case .ready: 1.0
        }
    }

    public var isReady: Bool { if case .ready = self { true } else { false } }
    public var isDownloading: Bool { if case .downloading = self { true } else { false } }
    public var isPaused: Bool { if case .paused = self { true } else { false } }
    public var errorMessage: String? { if case .failed(let message) = self { message } else { nil } }
    public var modelURL: URL? { if case .ready(let url) = self { url } else { nil } }
}

/// Errors surfaced during model storage resolution or transfer.
public enum ModelDownloadError: Error, LocalizedError, Equatable, Sendable {
    case insecureURL
    case invalidHTTPStatus(Int)
    case emptyDownloadedFile
    case storageUnavailable
    case transferFailed(String)

    public var errorDescription: String? {
        switch self {
        case .insecureURL: "Model downloads require a secure HTTPS URL."
        case .invalidHTTPStatus(let statusCode): "Model download failed with HTTP status \(statusCode)."
        case .emptyDownloadedFile: "Downloaded model file was empty."
        case .storageUnavailable: "Application Support directory is unavailable for model storage."
        case .transferFailed(let message): message
        }
    }
}

/// Resolves on-device model storage locations and marks them excluded from iCloud backups.
public enum ModelStorageLocator: Sendable {
    public static func modelsDirectoryURL(fileManager: FileManager = .default, baseDirectory: URL? = nil) throws -> URL {
        let rootDirectory: URL
        if let baseDirectory {
            rootDirectory = baseDirectory
        } else if let appSupport = try? fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ) {
            rootDirectory = appSupport
        } else {
            throw ModelDownloadError.storageUnavailable
        }
        let directoryURL = rootDirectory.appendingPathComponent(GemmaModelSpec.modelsDirectoryName, isDirectory: true)
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        try markExcludedFromBackup(directoryURL)
        return directoryURL
    }

    public static func modelFileURL(fileManager: FileManager = .default, baseDirectory: URL? = nil) throws -> URL {
        try modelsDirectoryURL(fileManager: fileManager, baseDirectory: baseDirectory)
            .appendingPathComponent(GemmaModelSpec.modelFileName, isDirectory: false)
    }

    public static func resumeDataFileURL(fileManager: FileManager = .default, baseDirectory: URL? = nil) throws -> URL {
        try modelsDirectoryURL(fileManager: fileManager, baseDirectory: baseDirectory)
            .appendingPathComponent(GemmaModelSpec.resumeFileName, isDirectory: false)
    }

    public static func markExcludedFromBackup(_ url: URL) throws {
        var targetURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try targetURL.setResourceValues(values)
    }

    static func fileSizeBytes(at url: URL, fileManager: FileManager) -> Int64 {
        guard fileManager.fileExists(atPath: url.path),
              let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              (attributes[.type] as? FileAttributeType) == .typeRegular else { return 0 }
        return (attributes[.size] as? NSNumber)?.int64Value ?? 0
    }
}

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
}

/// Production `URLSession` download transport supporting HTTPS enforcement and resume data.
public final class URLSessionModelDownloadTransport: NSObject, ModelDownloadTransport, @unchecked Sendable {
    private struct ActiveTransfer {
        let task: URLSessionDownloadTask
        let destinationURL: URL
        let onEvent: @Sendable (ModelDownloadEvent) -> Void
    }

    private let lock = NSLock()
    private let configuration: URLSessionConfiguration
    private var session: URLSession?
    private var delegateProxy: SessionDelegateProxy?
    private var activeTransfer: ActiveTransfer?

    public init(configuration: URLSessionConfiguration = .default) {
        self.configuration = (configuration.copy() as? URLSessionConfiguration) ?? configuration
        super.init()
    }

    deinit { session?.invalidateAndCancel() }

    public func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {
        guard sourceURL.scheme?.lowercased() == "https" else {
            onEvent(.failed(message: ModelDownloadError.insecureURL.localizedDescription, resumeData: nil)); return
        }
        guard destinationURL.isFileURL, !destinationURL.pathComponents.contains("..") else {
            onEvent(.failed(message: ModelDownloadError.storageUnavailable.localizedDescription, resumeData: nil))
            return
        }
        let (previousTask, newTask) = lock.withLock { () -> (URLSessionDownloadTask?, URLSessionDownloadTask?) in
            let previous = activeTransfer?.task
            let currentSession = lockedEnsureSession()
            let task: URLSessionDownloadTask
            if let resumeData, !resumeData.isEmpty {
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
            onEvent(.failed(message: ModelDownloadError.insecureURL.localizedDescription, resumeData: nil))
        }
    }

    public func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) {
        guard let current = popActiveTransfer() else { completion(nil); return }
        let onEvent = current.onEvent
        current.task.cancel(byProducingResumeData: { resumeData in
            onEvent(.paused(resumeData: resumeData))
            completion(resumeData)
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
        guard let current = popActiveTransfer(matching: downloadTask) else { return }
        guard let http = downloadTask.response as? HTTPURLResponse else {
            Self.fail(current, .invalidHTTPStatus(0)); return
        }
        guard http.url?.scheme?.lowercased() == "https" else { Self.fail(current, .insecureURL); return }
        guard (200...299).contains(http.statusCode) else {
            Self.fail(current, .invalidHTTPStatus(http.statusCode)); return
        }
        do {
            try Self.moveDownloadedFileAtomically(from: location, to: current.destinationURL)
            current.onEvent(.completed(fileURL: current.destinationURL))
        } catch {
            current.onEvent(.failed(message: error.localizedDescription, resumeData: nil))
        }
    }

    fileprivate func handleComplete(task: URLSessionTask, error: (any Error)?) {
        guard let current = popActiveTransfer(matching: task), let error else { return }
        let nsError = error as NSError
        let resumeData = nsError.userInfo[NSURLSessionDownloadTaskResumeData] as? Data
        let message = ModelDownloadError.transferFailed(error.localizedDescription).localizedDescription
        current.onEvent(.failed(message: message, resumeData: resumeData))
    }

    private func popActiveTransfer(matching task: URLSessionTask? = nil) -> ActiveTransfer? {
        lock.withLock {
            guard let transfer = activeTransfer else { return nil }
            if let task, transfer.task !== task { return nil }
            activeTransfer = nil
            return transfer
        }
    }

    private func lockedEnsureSession() -> URLSession {
        if let session { return session }
        let proxy = SessionDelegateProxy(owner: self)
        let created = URLSession(configuration: configuration, delegate: proxy, delegateQueue: nil)
        delegateProxy = proxy; session = created
        return created
    }

    private static func fail(_ current: ActiveTransfer, _ error: ModelDownloadError) {
        current.onEvent(.failed(message: error.localizedDescription, resumeData: nil))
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
        } else {
            try fileManager.moveItem(at: location, to: destinationURL)
        }
        guard ModelStorageLocator.fileSizeBytes(at: destinationURL, fileManager: fileManager) > 0 else {
            throw ModelDownloadError.emptyDownloadedFile
        }
        try ModelStorageLocator.markExcludedFromBackup(destinationURL)
    }
}

/// Observable coordinator managing resumable on-device Gemma model downloads and local storage.
@Observable
@MainActor
public final class ModelDownloadManager {
    public private(set) var state: ModelDownloadState
    public private(set) var hasResumeData: Bool
    public let sourceURL: URL

    private let baseDirectory: URL?
    private let fileManager: FileManager
    private let transport: any ModelDownloadTransport
    private var lastKnownProgress: Double = 0.0
    private var transferToken = UUID()
    private var isPausing = false

    public init(
        sourceURL: URL = GemmaModelSpec.downloadURL, baseDirectory: URL? = nil,
        fileManager: FileManager = .default, transport: (any ModelDownloadTransport)? = nil
    ) {
        self.sourceURL = sourceURL; self.baseDirectory = baseDirectory
        self.fileManager = fileManager; self.transport = transport ?? URLSessionModelDownloadTransport()
        self.state = .notDownloaded; self.hasResumeData = false
        refreshState()
    }

    public nonisolated static func clampedProgress(bytesWritten: Int64, totalBytes: Int64) -> Double {
        guard totalBytes > 0, bytesWritten > 0 else { return 0.0 }
        return min(1.0, max(0.0, Double(bytesWritten) / Double(totalBytes)))
    }

    public nonisolated static func formattedByteProgress(bytesWritten: Int64, totalBytes: Int64) -> String {
        let writtenText = formatByteCount(bytesWritten)
        guard totalBytes > 0 else { return writtenText }
        return "\(writtenText) / \(formatByteCount(totalBytes))"
    }

    public func startDownload() {
        guard sourceURL.scheme?.lowercased() == "https" else {
            state = .failed(ModelDownloadError.insecureURL.localizedDescription); return
        }
        guard !state.isDownloading else { return }
        do {
            let destinationURL = try resolvedModelURL()
            if fileSize(destinationURL) > 0 {
                try ModelStorageLocator.markExcludedFromBackup(destinationURL)
                isPausing = false; lastKnownProgress = 1.0; state = .ready(modelURL: destinationURL); return
            }
            let resumeData = try loadResumeData()
            hasResumeData = resumeData != nil
            let initial = min(1.0, max(0.0, state.isPaused ? state.progress : lastKnownProgress))
            let token = UUID(); transferToken = token; isPausing = false
            state = .downloading(progress: initial, bytesWritten: 0, totalBytes: GemmaModelSpec.expectedApproximateBytes)
            transport.startDownload(
                from: sourceURL, resumeData: resumeData, destinationURL: destinationURL
            ) { [weak self] event in
                Task { @MainActor [weak self] in
                    guard let self, self.transferToken == token else { return }
                    self.handleTransportEvent(event)
                }
            }
        } catch { state = .failed(error.localizedDescription) }
    }

    public func pauseDownload() {
        guard state.isDownloading, !isPausing else { return }
        isPausing = true
        let currentProgress = state.progress
        let token = transferToken
        transport.pauseDownload { [weak self] resumeData in
            Task { @MainActor [weak self] in
                guard let self, self.transferToken == token else { return }
                self.applyPaused(resumeData: resumeData, fallbackProgress: currentProgress)
            }
        }
    }

    public func resumeDownload() { guard !state.isDownloading, !state.isReady else { return }; startDownload() }
    public func retryDownload() { guard !state.isDownloading else { return }; startDownload() }

    public func cancelDownload() {
        transferToken = UUID(); isPausing = false
        transport.cancelDownload()
        clearPersistedResumeData(); lastKnownProgress = 0.0
        if let modelURL = try? resolvedModelURL(), fileSize(modelURL) > 0 {
            state = .ready(modelURL: modelURL)
        } else { state = .notDownloaded }
    }

    public func deleteDownloadedModel() throws {
        transferToken = UUID(); isPausing = false
        transport.cancelDownload()
        try removeItemIfExists(at: try resolvedModelURL())
        try removeItemIfExists(at: try resolvedResumeURL())
        hasResumeData = false; lastKnownProgress = 0.0; state = .notDownloaded
    }

    public func refreshState() {
        do {
            let modelURL = try resolvedModelURL()
            let resumeExists = fileSize(try resolvedResumeURL()) > 0
            if fileSize(modelURL) > 0 {
                try ModelStorageLocator.markExcludedFromBackup(modelURL)
                hasResumeData = resumeExists; lastKnownProgress = 1.0
                state = .ready(modelURL: modelURL); return
            }
            hasResumeData = resumeExists
            if state.isDownloading { return }
            if resumeExists {
                state = .paused(progress: state.isPaused ? state.progress : lastKnownProgress)
            } else { lastKnownProgress = 0.0; state = .notDownloaded }
        } catch { hasResumeData = false; state = .failed(error.localizedDescription) }
    }

    private func handleTransportEvent(_ event: ModelDownloadEvent) {
        switch event {
        case .progress(let bytesWritten, let totalBytes):
            guard state.isDownloading else { return }
            let progress = Self.clampedProgress(bytesWritten: bytesWritten, totalBytes: totalBytes)
            lastKnownProgress = progress
            state = .downloading(progress: progress, bytesWritten: bytesWritten, totalBytes: totalBytes)
        case .completed(let fileURL):
            guard state.isDownloading else { return }
            isPausing = false
            try? ModelStorageLocator.markExcludedFromBackup(fileURL)
            clearPersistedResumeData(); lastKnownProgress = 1.0; state = .ready(modelURL: fileURL)
        case .paused(let resumeData):
            applyPaused(resumeData: resumeData, fallbackProgress: nil)
        case .failed(let message, let resumeData):
            guard state.isDownloading else { return }
            isPausing = false; storeOrRefreshResumeData(resumeData); state = .failed(message)
        }
    }

    private func applyPaused(resumeData: Data?, fallbackProgress: Double?) {
        isPausing = false
        guard state.isDownloading else { return }
        storeOrRefreshResumeData(resumeData)
        let progress = fallbackProgress ?? state.progress
        lastKnownProgress = progress; state = .paused(progress: progress)
    }

    private func storeOrRefreshResumeData(_ resumeData: Data?) {
        if let resumeData, !resumeData.isEmpty { persistResumeData(resumeData) } else { refreshResumeDataFlag() }
    }

    private func resolvedModelURL() throws -> URL {
        try ModelStorageLocator.modelFileURL(fileManager: fileManager, baseDirectory: baseDirectory)
    }

    private func resolvedResumeURL() throws -> URL {
        try ModelStorageLocator.resumeDataFileURL(fileManager: fileManager, baseDirectory: baseDirectory)
    }

    private func fileSize(_ url: URL) -> Int64 { ModelStorageLocator.fileSizeBytes(at: url, fileManager: fileManager) }

    private func loadResumeData() throws -> Data? {
        let resumeURL = try resolvedResumeURL()
        guard fileSize(resumeURL) > 0 else { return nil }
        let data = try Data(contentsOf: resumeURL)
        return data.isEmpty ? nil : data
    }

    private func persistResumeData(_ data: Data) {
        guard let resumeURL = try? resolvedResumeURL() else { return }
        do {
            try data.write(to: resumeURL, options: .atomic)
            try ModelStorageLocator.markExcludedFromBackup(resumeURL)
            hasResumeData = true
        } catch { hasResumeData = false }
    }

    private func clearPersistedResumeData() {
        if let resumeURL = try? resolvedResumeURL() { try? removeItemIfExists(at: resumeURL) }
        hasResumeData = false
    }

    private func refreshResumeDataFlag() {
        guard let resumeURL = try? resolvedResumeURL() else { hasResumeData = false; return }
        hasResumeData = fileSize(resumeURL) > 0
    }

    private func removeItemIfExists(at url: URL) throws {
        if fileManager.fileExists(atPath: url.path) { try fileManager.removeItem(at: url) }
    }

    private nonisolated static func formatByteCount(_ bytes: Int64) -> String {
        let clamped = max(Int64(0), bytes)
        let locale = Locale(identifier: "en_US_POSIX")
        if clamped >= 1_000_000_000 { return String(format: "%.2f GB", locale: locale, Double(clamped) / 1e9) }
        if clamped >= 1_000_000 { return "\(clamped / 1_000_000) MB" }
        if clamped >= 1_000 { return "\(clamped / 1_000) KB" }
        return "\(clamped) B"
    }
}
