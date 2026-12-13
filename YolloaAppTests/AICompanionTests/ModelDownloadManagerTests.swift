import Foundation
import XCTest

@testable import YolloaApp

private final class MockModelDownloadTransport: ModelDownloadTransport, @unchecked Sendable {
    struct StartInvocation: Equatable { let sourceURL: URL; let resumeData: Data?; let destinationURL: URL }

    private let lock = NSLock()
    private var _startInvocations: [StartInvocation] = []
    private var _pauseCallCount = 0
    private var _cancelCallCount = 0
    private var _pauseResumeDataToProduce: Data?
    private var currentOnEvent: (@Sendable (ModelDownloadEvent) -> Void)?

    var startInvocations: [StartInvocation] { lock.withLock { _startInvocations } }
    var pauseCallCount: Int { lock.withLock { _pauseCallCount } }
    var cancelCallCount: Int { lock.withLock { _cancelCallCount } }
    var pauseResumeDataToProduce: Data? {
        get { lock.withLock { _pauseResumeDataToProduce } }
        set { lock.withLock { _pauseResumeDataToProduce = newValue } }
    }
    var latestOnEvent: (@Sendable (ModelDownloadEvent) -> Void)? { lock.withLock { currentOnEvent } }

    func startDownload(
        from sourceURL: URL, resumeData: Data?, destinationURL: URL,
        onEvent: @escaping @Sendable (ModelDownloadEvent) -> Void
    ) {
        lock.withLock {
            _startInvocations.append(
                StartInvocation(sourceURL: sourceURL, resumeData: resumeData, destinationURL: destinationURL)
            )
            currentOnEvent = onEvent
        }
    }

    func pauseDownload(completion: @escaping @Sendable (Data?) -> Void) {
        let (data, handler) = lock.withLock { () -> (Data?, (@Sendable (ModelDownloadEvent) -> Void)?) in
            _pauseCallCount += 1; return (_pauseResumeDataToProduce, currentOnEvent)
        }
        handler?(.paused(resumeData: data))
        completion(data)
    }

    func cancelDownload() { lock.withLock { _cancelCallCount += 1; currentOnEvent = nil } }

    func emit(_ event: ModelDownloadEvent) {
        let handler = lock.withLock { currentOnEvent }
        handler?(event)
    }
}

private final class FailingFileManager: FileManager, @unchecked Sendable {
    override func url(
        for directory: FileManager.SearchPathDirectory, in domain: FileManager.SearchPathDomainMask,
        appropriateFor url: URL?, create shouldCreate: Bool
    ) throws -> URL { throw ModelDownloadError.storageUnavailable }
}

private enum StubOutcome: Sendable {
    case response(statusCode: Int, data: Data)
    case redirect(to: URL, statusCode: Int)
    case failure(NSError)
}

private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    nonisolated(unsafe) private static var outcomes: [String: StubOutcome] = [:]
    nonisolated(unsafe) private static var seenURLs: [String] = []

    static func reset() { lock.withLock { outcomes.removeAll(); seenURLs.removeAll() } }
    static func register(_ urlString: String, outcome: StubOutcome) {
        lock.withLock { outcomes[urlString.lowercased()] = outcome }
    }
    static func requestedURLs() -> [String] { lock.withLock { seenURLs } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let key = url.absoluteString.lowercased()
        let entry = Self.lock.withLock { () -> StubOutcome? in Self.seenURLs.append(key); return Self.outcomes[key] }
        switch entry {
        case .response(let statusCode, let data):
            if let http = HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil) {
                client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            }
            if !data.isEmpty { client?.urlProtocol(self, didLoad: data) }
            client?.urlProtocolDidFinishLoading(self)
        case .redirect(let targetURL, let statusCode):
            if let http = HTTPURLResponse(
                url: url, statusCode: statusCode, httpVersion: nil,
                headerFields: ["Location": targetURL.absoluteString]
            ) {
                client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: targetURL), redirectResponse: http)
                client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
                client?.urlProtocolDidFinishLoading(self)
            }
        case .failure(let error): client?.urlProtocol(self, didFailWithError: error)
        case nil: client?.urlProtocol(self, didFailWithError: NSError(domain: "StubURLProtocol", code: -1))
        }
    }
}

private final class EventCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var events: [ModelDownloadEvent] = []

    func record(_ event: ModelDownloadEvent) -> Bool {
        lock.withLock { events.append(event) }
        if case .completed = event { return true }
        if case .failed = event { return true }
        return false
    }

    func snapshot() -> [ModelDownloadEvent] { lock.withLock { events } }
}

private struct ErrorCase { let error: ModelDownloadError; let expectedDescription: String }
private struct ClampingCase { let written: Int64; let total: Int64; let expected: Double }
private struct FormatCase { let written: Int64; let total: Int64; let expected: String }
private struct StateExpectation {
    let state: ModelDownloadState; let progress: Double; let isReady: Bool
    let isDownloading: Bool; let isPaused: Bool; let errorMessage: String?; let modelURL: URL?
}
private struct TransportStubCase {
    let urlString: String; let outcome: StubOutcome?; let expected: ModelDownloadEvent?
}

final class ModelDownloadManagerTests: XCTestCase {
    private var tempRootURL: URL?

    override func setUpWithError() throws {
        try super.setUpWithError()
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ModelDownloadManagerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        tempRootURL = root
    }

    override func tearDownWithError() throws {
        if let tempRootURL, FileManager.default.fileExists(atPath: tempRootURL.path) {
            try FileManager.default.removeItem(at: tempRootURL)
        }
        tempRootURL = nil
        try super.tearDownWithError()
    }

    private func makeBaseDirectory() throws -> URL { try XCTUnwrap(tempRootURL) }

    @MainActor
    private func drainMainActorQueue() async {
        await Task.yield(); try? await Task.sleep(for: .milliseconds(15)); await Task.yield()
    }

    func testGemmaModelSpecErrorsAndStorageLocator() throws {
        XCTAssertEqual(GemmaModelSpec.modelFileName, "gemma-4-E2B-it.litertlm")
        XCTAssertEqual(GemmaModelSpec.resumeFileName, "gemma-4-E2B-it.litertlm.resume")
        XCTAssertEqual(GemmaModelSpec.modelsDirectoryName, "LiteRTModels")
        XCTAssertEqual(GemmaModelSpec.huggingFaceRepo, "litert-community/gemma-4-E2B-it-litert-lm")
        XCTAssertEqual(GemmaModelSpec.expectedApproximateBytes, 2_600_000_000)
        XCTAssertEqual(
            GemmaModelSpec.downloadURL.absoluteString,
            "https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm/resolve/main/gemma-4-E2B-it.litertlm"
        )
        let errCases = [
            ErrorCase(error: .insecureURL, expectedDescription: "Model downloads require a secure HTTPS URL."),
            ErrorCase(error: .invalidHTTPStatus(503), expectedDescription: "Model download failed with HTTP status 503."),
            ErrorCase(error: .emptyDownloadedFile, expectedDescription: "Downloaded model file was empty."),
            ErrorCase(
                error: .storageUnavailable,
                expectedDescription: "Application Support directory is unavailable for model storage."
            ),
            ErrorCase(error: .transferFailed("Timed out"), expectedDescription: "Timed out")
        ]
        for item in errCases { XCTAssertEqual(item.error.errorDescription, item.expectedDescription) }

        let baseDir = try makeBaseDirectory()
        let dirURL = try ModelStorageLocator.modelsDirectoryURL(baseDirectory: baseDir)
        let modelURL = try ModelStorageLocator.modelFileURL(baseDirectory: baseDir)
        let resumeURL = try ModelStorageLocator.resumeDataFileURL(baseDirectory: baseDir)
        XCTAssertEqual(dirURL.lastPathComponent, "LiteRTModels")
        XCTAssertEqual(modelURL.lastPathComponent, "gemma-4-E2B-it.litertlm")
        XCTAssertEqual(resumeURL.lastPathComponent, "gemma-4-E2B-it.litertlm.resume")
        XCTAssertEqual(ModelStorageLocator.fileSizeBytes(at: dirURL, fileManager: .default), 0)
        XCTAssertEqual(try dirURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)

        try Data("weights".utf8).write(to: modelURL, options: .atomic)
        try ModelStorageLocator.markExcludedFromBackup(modelURL)
        XCTAssertEqual(try modelURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)

        let defaultDir = try ModelStorageLocator.modelsDirectoryURL()
        XCTAssertEqual(Array(defaultDir.pathComponents.suffix(2)), ["Application Support", "LiteRTModels"])
        XCTAssertEqual(try defaultDir.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    func testStatePropertiesProgressClampingAndFormattedBytes() throws {
        let sampleURL = try makeBaseDirectory().appendingPathComponent("model.litertlm")
        let stateCases = [
            StateExpectation(
                state: .notDownloaded, progress: 0, isReady: false,
                isDownloading: false, isPaused: false, errorMessage: nil, modelURL: nil
            ),
            StateExpectation(
                state: .downloading(progress: 0.4, bytesWritten: 40, totalBytes: 100),
                progress: 0.4, isReady: false, isDownloading: true, isPaused: false, errorMessage: nil, modelURL: nil
            ),
            StateExpectation(
                state: .paused(progress: 0.65), progress: 0.65, isReady: false,
                isDownloading: false, isPaused: true, errorMessage: nil, modelURL: nil
            ),
            StateExpectation(
                state: .ready(modelURL: sampleURL), progress: 1, isReady: true,
                isDownloading: false, isPaused: false, errorMessage: nil, modelURL: sampleURL
            ),
            StateExpectation(
                state: .failed("Offline"), progress: 0, isReady: false,
                isDownloading: false, isPaused: false, errorMessage: "Offline", modelURL: nil
            )
        ]
        for item in stateCases {
            XCTAssertEqual(item.state.progress, item.progress, accuracy: 0.0001)
            XCTAssertEqual(item.state.isReady, item.isReady)
            XCTAssertEqual(item.state.isDownloading, item.isDownloading)
            XCTAssertEqual(item.state.isPaused, item.isPaused)
            XCTAssertEqual(item.state.errorMessage, item.errorMessage)
            XCTAssertEqual(item.state.modelURL, item.modelURL)
        }
        let clampingCases = [
            ClampingCase(written: -5, total: 100, expected: 0.0), ClampingCase(written: 0, total: 100, expected: 0.0),
            ClampingCase(written: 1, total: 2, expected: 0.5), ClampingCase(written: 50, total: 100, expected: 0.5),
            ClampingCase(written: 1, total: 1, expected: 1.0), ClampingCase(written: 180, total: 100, expected: 1.0),
            ClampingCase(written: 50, total: 0, expected: 0.0), ClampingCase(written: 50, total: -10, expected: 0.0)
        ]
        for item in clampingCases {
            let actual = ModelDownloadManager.clampedProgress(bytesWritten: item.written, totalBytes: item.total)
            XCTAssertEqual(actual, item.expected, accuracy: 0.0001)
        }
        let formatCases = [
            FormatCase(written: 1_300_000_000, total: 2_600_000_000, expected: "1.30 GB / 2.60 GB"),
            FormatCase(written: 520_000_000, total: 2_600_000_000, expected: "520 MB / 2.60 GB"),
            FormatCase(written: 512_000, total: 1_000_000, expected: "512 KB / 1 MB"),
            FormatCase(written: 500, total: 0, expected: "500 B"),
            FormatCase(written: -20, total: 1_000, expected: "0 B / 1 KB")
        ]
        for item in formatCases {
            let actual = ModelDownloadManager.formattedByteProgress(bytesWritten: item.written, totalBytes: item.total)
            XCTAssertEqual(actual, item.expected)
        }
    }

    @MainActor
    func testInitialStateDetectionFromDisk() throws {
        let baseDir = try makeBaseDirectory()
        let transport = MockModelDownloadTransport()
        let emptyManager = ModelDownloadManager(baseDirectory: baseDir, transport: transport)
        XCTAssertEqual(emptyManager.state, .notDownloaded)
        XCTAssertFalse(emptyManager.hasResumeData)

        let modelURL = try ModelStorageLocator.modelFileURL(baseDirectory: baseDir)
        let resumeURL = try ModelStorageLocator.resumeDataFileURL(baseDirectory: baseDir)
        try FileManager.default.createDirectory(at: modelURL, withIntermediateDirectories: true)
        emptyManager.refreshState()
        XCTAssertEqual(emptyManager.state, .notDownloaded)
        try FileManager.default.removeItem(at: modelURL)

        try Data().write(to: modelURL, options: .atomic); try Data().write(to: resumeURL, options: .atomic)
        emptyManager.refreshState()
        XCTAssertEqual(emptyManager.state, .notDownloaded); XCTAssertFalse(emptyManager.hasResumeData)

        try Data([0x01]).write(to: resumeURL, options: .atomic)
        let pausedManager = ModelDownloadManager(baseDirectory: baseDir, transport: transport)
        XCTAssertEqual(pausedManager.state, .paused(progress: 0.0)); XCTAssertTrue(pausedManager.hasResumeData)

        try Data([0x02]).write(to: modelURL, options: .atomic)
        let readyManager = ModelDownloadManager(baseDirectory: baseDir, transport: transport)
        XCTAssertEqual(readyManager.state, .ready(modelURL: modelURL))
        XCTAssertEqual(try modelURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)

        XCTAssertThrowsError(try ModelStorageLocator.modelsDirectoryURL(fileManager: FailingFileManager())) { err in
            XCTAssertEqual(err as? ModelDownloadError, .storageUnavailable)
        }
        let unavailableManager = ModelDownloadManager(fileManager: FailingFileManager(), transport: transport)
        XCTAssertEqual(unavailableManager.state, .failed(ModelDownloadError.storageUnavailable.localizedDescription))
    }

    @MainActor
    func testResumableLifecycleFailureRetryAndStaleTokenProtection() async throws {
        let baseDir = try makeBaseDirectory()
        let transport = MockModelDownloadTransport()
        let resumeBlob = Data("resume-checkpoint-v1".utf8)
        transport.pauseResumeDataToProduce = resumeBlob
        let manager = ModelDownloadManager(baseDirectory: baseDir, transport: transport)
        let destURL = try ModelStorageLocator.modelFileURL(baseDirectory: baseDir)
        let resumeURL = try ModelStorageLocator.resumeDataFileURL(baseDirectory: baseDir)

        manager.startDownload()
        XCTAssertTrue(manager.state.isDownloading)
        let staleHandler = try XCTUnwrap(transport.latestOnEvent)
        manager.startDownload()
        XCTAssertEqual(transport.startInvocations.count, 1)

        transport.emit(.progress(bytesWritten: 1_300_000_000, totalBytes: 2_600_000_000))
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .downloading(progress: 0.5, bytesWritten: 1_300_000_000, totalBytes: 2_600_000_000))

        manager.pauseDownload()
        manager.pauseDownload()
        await drainMainActorQueue()
        XCTAssertEqual(transport.pauseCallCount, 1)
        XCTAssertEqual(manager.state, .paused(progress: 0.5))
        XCTAssertTrue(manager.hasResumeData)
        XCTAssertEqual(try Data(contentsOf: resumeURL), resumeBlob)

        manager.resumeDownload()
        XCTAssertEqual(transport.startInvocations.count, 2)
        XCTAssertEqual(transport.startInvocations.last?.resumeData, resumeBlob)

        staleHandler(.failed(message: "Stale error", resumeData: nil))
        staleHandler(.completed(fileURL: destURL))
        await drainMainActorQueue()
        XCTAssertTrue(manager.state.isDownloading)

        transport.emit(.failed(message: "Connection lost", resumeData: Data("retry-blob".utf8)))
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .failed("Connection lost")); XCTAssertTrue(manager.hasResumeData)

        manager.retryDownload()
        XCTAssertEqual(transport.startInvocations.last?.resumeData, Data("retry-blob".utf8))
        let preCancelHandler = try XCTUnwrap(transport.latestOnEvent)
        manager.cancelDownload()
        XCTAssertEqual(manager.state, .notDownloaded); XCTAssertFalse(manager.hasResumeData)
        preCancelHandler(.completed(fileURL: destURL))
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .notDownloaded)

        manager.startDownload()
        try Data("complete-gemma-weights".utf8).write(to: destURL, options: .atomic)
        transport.emit(.completed(fileURL: destURL))
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .ready(modelURL: destURL))
        XCTAssertEqual(try destURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)

        try manager.deleteDownloadedModel()
        XCTAssertEqual(manager.state, .notDownloaded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: destURL.path))

        let badURL = try XCTUnwrap(URL(string: "http://huggingface.co/model.litertlm"))
        let badManager = ModelDownloadManager(sourceURL: badURL, baseDirectory: baseDir, transport: transport)
        badManager.startDownload()
        XCTAssertEqual(badManager.state, .failed(ModelDownloadError.insecureURL.localizedDescription))
    }
}

final class URLSessionModelDownloadTransportTests: XCTestCase {
    private var tempRootURL: URL?

    override func setUpWithError() throws {
        try super.setUpWithError(); StubURLProtocol.reset()
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("TransportTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        tempRootURL = root
    }

    override func tearDownWithError() throws {
        StubURLProtocol.reset()
        if let tempRootURL, FileManager.default.fileExists(atPath: tempRootURL.path) {
            try FileManager.default.removeItem(at: tempRootURL)
        }
        tempRootURL = nil
        try super.tearDownWithError()
    }

    private func makeStubTransport(baseDir: URL) -> (URLSessionModelDownloadTransport, URL) {
        let destURL = baseDir.appendingPathComponent("Nested/model.litertlm", isDirectory: false)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return (URLSessionModelDownloadTransport(configuration: config), destURL)
    }

    func testTransportHTTPSStatusCodesAndRedirects() async throws {
        let (transport, destURL) = makeStubTransport(baseDir: try XCTUnwrap(tempRootURL))
        let insecureMsg = ModelDownloadError.insecureURL.localizedDescription
        let emptyMsg = ModelDownloadError.emptyDownloadedFile.localizedDescription
        let httpTarget = try XCTUnwrap(URL(string: "http://example.com/downgraded.bin"))
        let status199 = ModelDownloadError.invalidHTTPStatus(199).localizedDescription
        let status300 = ModelDownloadError.invalidHTTPStatus(300).localizedDescription
        let status302 = ModelDownloadError.invalidHTTPStatus(302).localizedDescription
        let cases = [
            TransportStubCase(
                urlString: "HTTPS://example.com/200.bin",
                outcome: .response(statusCode: 200, data: Data("ok".utf8)), expected: .completed(fileURL: destURL)
            ),
            TransportStubCase(
                urlString: "https://example.com/299.bin",
                outcome: .response(statusCode: 299, data: Data("v2".utf8)), expected: .completed(fileURL: destURL)
            ),
            TransportStubCase(
                urlString: "https://example.com/199.bin",
                outcome: .response(statusCode: 199, data: Data("x".utf8)),
                expected: .failed(message: status199, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "https://example.com/300.bin",
                outcome: .response(statusCode: 300, data: Data("x".utf8)),
                expected: .failed(message: status300, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "https://example.com/empty.bin",
                outcome: .response(statusCode: 200, data: Data()), expected: .failed(message: emptyMsg, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "https://example.com/redir.bin",
                outcome: .redirect(to: httpTarget, statusCode: 302),
                expected: .failed(message: status302, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "https://example.com/err.bin",
                outcome: .failure(NSError(domain: "Net", code: -1009)), expected: nil
            ),
            TransportStubCase(
                urlString: "http://example.com/bad.bin",
                outcome: nil, expected: .failed(message: insecureMsg, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "file:///tmp/bad.bin",
                outcome: nil, expected: .failed(message: insecureMsg, resumeData: nil)
            )
        ]
        for item in cases {
            if let outcome = item.outcome { StubURLProtocol.register(item.urlString, outcome: outcome) }
            let url = try XCTUnwrap(URL(string: item.urlString))
            let done = expectation(description: item.urlString)
            let collector = EventCollector()
            transport.startDownload(from: url, resumeData: Data(), destinationURL: destURL) { event in
                if collector.record(event) { done.fulfill() }
            }
            await fulfillment(of: [done], timeout: 2.0)
            let recorded = collector.snapshot()
            if let expected = item.expected { XCTAssertEqual(recorded.last, expected) } else {
                guard case .failed(let msg, _) = recorded.last else { return XCTFail("Expected failure") }
                XCTAssertFalse(msg.isEmpty)
            }
        }
        XCTAssertFalse(StubURLProtocol.requestedURLs().contains(httpTarget.absoluteString.lowercased()))
        XCTAssertEqual(try destURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    func testTransportPathTraversalResumeDataAndCleanup() async throws {
        let baseDir = try XCTUnwrap(tempRootURL)
        var transport: URLSessionModelDownloadTransport? = makeStubTransport(baseDir: baseDir).0
        let destURL = makeStubTransport(baseDir: baseDir).1
        let validURL = try XCTUnwrap(URL(string: "https://example.com/200.bin"))

        let traversalURL = baseDir.appendingPathComponent("Nested/../escape.litertlm", isDirectory: false)
        let traversalDone = expectation(description: "Path traversal rejected")
        transport?.startDownload(from: validURL, resumeData: nil, destinationURL: traversalURL) { event in
            let expected = ModelDownloadError.storageUnavailable.localizedDescription
            XCTAssertEqual(event, .failed(message: expected, resumeData: nil))
            traversalDone.fulfill()
        }
        await fulfillment(of: [traversalDone], timeout: 1.0)

        let tamperedDone = expectation(description: "Tampered resume data rejected")
        transport?.startDownload(from: validURL, resumeData: Data("tampered".utf8), destinationURL: destURL) { event in
            guard case .failed(let msg, _) = event else {
                XCTFail("Expected insecureURL failure"); tamperedDone.fulfill(); return
            }
            XCTAssertTrue(msg.localizedCaseInsensitiveContains("HTTPS"))
            tamperedDone.fulfill()
        }
        await fulfillment(of: [tamperedDone], timeout: 1.0)

        let pauseDone = expectation(description: "Idle pause completes with nil")
        transport?.pauseDownload { data in XCTAssertNil(data); pauseDone.fulfill() }
        transport?.cancelDownload()
        await fulfillment(of: [pauseDone], timeout: 1.0)
        transport = nil
    }
}
