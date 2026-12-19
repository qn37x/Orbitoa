import Foundation
import Observation
#if canImport(os)
import os
#endif

/// Specification and Hugging Face download source for the Gemma 4 LiteRT-LM model.
public enum GemmaModelSpec: Sendable {
    public static let modelFileName = "gemma-4-E2B-it.litertlm"
    public static let resumeFileName = "gemma-4-E2B-it.litertlm.resume"
    public static let modelsDirectoryName = "OrbitoaModels"
    public static let huggingFaceRepo = "litert-community/gemma-4-E2B-it-litert-lm"
    public static let expectedApproximateBytes: Int64 = 2_600_000_000
    public static let minimumValidModelBytes: Int64 = 100_000_000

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
    case insecureURL, invalidHTTPStatus(Int), emptyDownloadedFile, corruptedDownloadedFile
    case storageUnavailable, transferFailed(String)

    public var errorDescription: String? {
        switch self {
        case .insecureURL: "Orbitoa needs a secure connection to get ready."
        case .invalidHTTPStatus: "Orbitoa couldn't be reached right now. Please try again in a moment."
        case .emptyDownloadedFile: "Orbitoa's setup file came through empty. Please try again."
        case .corruptedDownloadedFile: "Orbitoa's setup file looked incomplete and was cleared. Please download again."
        case .storageUnavailable: "Orbitoa couldn't access storage on your device."
        case .transferFailed: "Orbitoa paused while getting ready. Check your connection and try again."
        }
    }
}

/// Resolves on-device model storage locations and marks them excluded from iCloud backups.
public enum ModelStorageLocator: Sendable {
    public static func modelsDirectoryURL(fileManager: FileManager = .default, baseDirectory: URL? = nil) throws -> URL {
        let rootDirectory: URL
        if let baseDirectory { rootDirectory = baseDirectory } else if let appSupport = try? fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ) { rootDirectory = appSupport } else { throw ModelDownloadError.storageUnavailable }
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
        var targetURL = url; var values = URLResourceValues()
        values.isExcludedFromBackup = true; try targetURL.setResourceValues(values)
    }

    static func fileSizeBytes(at url: URL, fileManager: FileManager) -> Int64 {
        guard fileManager.fileExists(atPath: url.path),
              let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              (attributes[.type] as? FileAttributeType) == .typeRegular else { return 0 }
        return (attributes[.size] as? NSNumber)?.int64Value ?? 0
    }
}

/// Observable coordinator managing resumable on-device Gemma model downloads and local storage.
@Observable
@MainActor
public final class ModelDownloadManager {
    public static let shared = ModelDownloadManager()

    #if canImport(os)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.orbitoa.app", category: "ModelDownloadManager"
    )
    #endif

    public private(set) var state: ModelDownloadState
    public private(set) var hasResumeData: Bool
    public let sourceURL: URL

    private let baseDirectory: URL?
    private let fileManager: FileManager
    private let transport: any ModelDownloadTransport
    private let minimumValidModelBytes: Int64
    private var lastKnownProgress: Double = 0.0
    private var transferToken = UUID()
    private var isPausing = false

    public init(
        sourceURL: URL = GemmaModelSpec.downloadURL, baseDirectory: URL? = nil,
        fileManager: FileManager = .default, transport: (any ModelDownloadTransport)? = nil,
        minimumValidModelBytes: Int64 = GemmaModelSpec.minimumValidModelBytes
    ) {
        let resolvedTransport = transport ?? URLSessionModelDownloadTransport.sharedBackground
        self.sourceURL = sourceURL; self.baseDirectory = baseDirectory
        self.fileManager = fileManager; self.transport = resolvedTransport
        self.minimumValidModelBytes = max(1, minimumValidModelBytes)
        self.state = .notDownloaded; self.hasResumeData = false
        if (resolvedTransport as AnyObject) === URLSessionModelDownloadTransport.sharedBackground {
            BackgroundDownloadSessionCoordinator.shared.registerManager(self)
        }
        refreshState()
    }

    public static func handleBackgroundSessionEvents(identifier: String, completionHandler: @escaping () -> Void) {
        BackgroundDownloadSessionCoordinator.shared.handleEvents(for: identifier, completionHandler: completionHandler)
    }

    public static func completeBackgroundSessionEvents(for identifier: String?) {
        BackgroundDownloadSessionCoordinator.shared.finishEvents(for: identifier)
    }

    public nonisolated static func clampedProgress(bytesWritten: Int64, totalBytes: Int64) -> Double {
        guard totalBytes > 0, bytesWritten > 0 else { return 0.0 }
        return min(1.0, max(0.0, Double(bytesWritten) / Double(totalBytes)))
    }

    public nonisolated static func formattedByteProgress(bytesWritten: Int64, totalBytes: Int64) -> String {
        let writtenText = formatByteCount(bytesWritten)
        return totalBytes > 0 ? "\(writtenText) / \(formatByteCount(totalBytes))" : writtenText
    }

    public func startDownload() {
        guard sourceURL.scheme?.lowercased() == "https" else {
            state = .failed(ModelDownloadError.insecureURL.localizedDescription); return
        }
        guard !state.isDownloading else { return }
        do {
            let destinationURL = try resolvedModelURL()
            if validateOrPurgeModelFile(at: destinationURL) == .valid {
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
        isPausing = true; let currentProgress = state.progress; let token = transferToken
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
        transferToken = UUID(); isPausing = false; transport.cancelDownload()
        clearPersistedResumeData(); lastKnownProgress = 0.0
        if let modelURL = try? resolvedModelURL(), validateOrPurgeModelFile(at: modelURL) == .valid {
            state = .ready(modelURL: modelURL)
        } else { state = .notDownloaded }
    }

    public func deleteDownloadedModel() throws { try resetStoredModelState(throwingOnFailure: true) }
    public func invalidateCorruptedModel() { try? resetStoredModelState(throwingOnFailure: false) }

    public func refreshState() {
        do {
            let modelURL = try resolvedModelURL()
            let resumeExists = fileSize(try resolvedResumeURL()) > 0
            let status = validateOrPurgeModelFile(at: modelURL)
            if status == .valid {
                try ModelStorageLocator.markExcludedFromBackup(modelURL)
                hasResumeData = resumeExists; lastKnownProgress = 1.0; state = .ready(modelURL: modelURL); return
            }
            hasResumeData = resumeExists; if state.isDownloading { return }
            if status == .purgedCorrupted || !resumeExists { lastKnownProgress = 0.0; state = .notDownloaded } else {
                state = .paused(progress: state.isPaused ? state.progress : lastKnownProgress)
            }
        } catch { hasResumeData = false; state = .failed(error.localizedDescription) }
    }

    private enum ModelFileValidation { case valid, missing, purgedCorrupted }

    private func validateOrPurgeModelFile(at modelURL: URL) -> ModelFileValidation {
        let size = fileSize(modelURL); if size >= minimumValidModelBytes { return .valid }
        guard size > 0 else { return .missing }
        Self.logWarning("Deleted truncated model file (\(size) bytes < \(minimumValidModelBytes) bytes).")
        try? removeItemIfExists(at: modelURL); return .purgedCorrupted
    }

    private func resetStoredModelState(throwingOnFailure: Bool) throws {
        transferToken = UUID(); isPausing = false; transport.cancelDownload()
        if throwingOnFailure {
            try removeItemIfExists(at: try resolvedModelURL()); try removeItemIfExists(at: try resolvedResumeURL())
        } else {
            if let modelURL = try? resolvedModelURL() { try? removeItemIfExists(at: modelURL) }
            if let resumeURL = try? resolvedResumeURL() { try? removeItemIfExists(at: resumeURL) }
        }
        hasResumeData = false; lastKnownProgress = 0.0; state = .notDownloaded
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
            isPausing = false; clearPersistedResumeData()
            guard validateOrPurgeModelFile(at: fileURL) == .valid else {
                lastKnownProgress = 0.0; state = .notDownloaded; return
            }
            try? ModelStorageLocator.markExcludedFromBackup(fileURL)
            lastKnownProgress = 1.0; state = .ready(modelURL: fileURL)
        case .paused(let resumeData): applyPaused(resumeData: resumeData, fallbackProgress: nil)
        case .failed(let message, let resumeData):
            guard state.isDownloading else { return }
            isPausing = false; storeOrRefreshResumeData(resumeData); state = .failed(message)
        }
    }

    private func applyPaused(resumeData: Data?, fallbackProgress: Double?) {
        isPausing = false; guard state.isDownloading else { return }
        storeOrRefreshResumeData(resumeData)
        let progress = fallbackProgress ?? state.progress; lastKnownProgress = progress; state = .paused(progress: progress)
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
        let resumeURL = try resolvedResumeURL(); guard fileSize(resumeURL) > 0 else { return nil }
        let data = try Data(contentsOf: resumeURL); return data.isEmpty ? nil : data
    }
    private func persistResumeData(_ data: Data) {
        guard let resumeURL = try? resolvedResumeURL() else { return }
        do {
            try data.write(to: resumeURL, options: .atomic); try ModelStorageLocator.markExcludedFromBackup(resumeURL)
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
    private static func logWarning(_ message: String) {
        #if canImport(os)
        logger.warning("\(message, privacy: .public)")
        #endif
    }
    private nonisolated static func formatByteCount(_ bytes: Int64) -> String {
        let clamped = max(Int64(0), bytes); let locale = Locale(identifier: "en_US_POSIX")
        if clamped >= 1_000_000_000 { return String(format: "%.2f GB", locale: locale, Double(clamped) / 1e9) }
        if clamped >= 1_000_000 { return "\(clamped / 1_000_000) MB" }
        if clamped >= 1_000 { return "\(clamped / 1_000) KB" }
        return "\(clamped) B"
    }
}
