import Foundation
import XCTest

@testable import LiviiApp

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
        handler?(.paused(resumeData: data)); completion(data)
    }

    func cancelDownload() { lock.withLock { _cancelCallCount += 1; currentOnEvent = nil } }
    func emit(_ event: ModelDownloadEvent) { lock.withLock { currentOnEvent }?(event) }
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
    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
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
    private let lock = NSLock(); private var events: [ModelDownloadEvent] = []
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

class TempDirTestCase: XCTestCase {
    private var tempRootURL: URL?

    override func setUpWithError() throws {
        try super.setUpWithError()
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("LiviiModelDownloadTests-\(UUID().uuidString)", isDirectory: true)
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

    func makeBaseDirectory() throws -> URL { try XCTUnwrap(tempRootURL) }
}

final class LiviiModelDownloadManagerTests: TempDirTestCase {
    @MainActor
    private func drainMainActorQueue() async {
        await Task.yield(); try? await Task.sleep(for: .milliseconds(15)); await Task.yield()
    }

    func testLiviiModelSpecErrorsAndStorageLocator() throws {
        XCTAssertEqual(LiviiModelSpec.modelFileName(for: .compact2B), "livii-qwen35-4b-v4-1-mlx-4bit.safetensors")
        XCTAssertEqual(LiviiModelSpec.resumeFileName(for: .compact2B), "livii-qwen35-4b-v4-1-mlx-4bit.resume")
        XCTAssertEqual(LiviiModelSpec.modelsDirectoryName, "LiviiModels")
        XCTAssertEqual(LiviiModelSpec.huggingFaceRepo(for: .compact2B), "qn37x/livii-qwen35-4b-v4-1-mlx-4bit")
        XCTAssertEqual(LiviiModelSpec.huggingFaceRepo(for: .balanced4B), "qn37x/livii-qwen35-4b-v4-1-mlx-4bit")
        XCTAssertEqual(LiviiModelSpec.expectedApproximateBytes(for: .compact2B), 3_034_300_072)
        XCTAssertEqual(LiviiModelSpec.expectedApproximateBytes(for: .balanced4B), 3_034_300_072)
        XCTAssertEqual(LiviiModelSpec.minimumValidModelBytes, 100_000_000)
        XCTAssertEqual(
            LiviiModelSpec.downloadURL(for: .compact2B).absoluteString,
            "https://huggingface.co/qn37x/livii-qwen35-4b-v4-1-mlx-4bit/resolve/main/model.safetensors"
        )
        let errCases = [
            ErrorCase(error: .insecureURL, expectedDescription: "A secure connection is needed to finish setup."),
            ErrorCase(
                error: .invalidHTTPStatus(503),
                expectedDescription: "Couldn’t reach the setup server right now. Try again in a moment."
            ),
            ErrorCase(
                error: .emptyDownloadedFile,
                expectedDescription: "The setup file didn’t finish properly. Tap Retry to download again."
            ),
            ErrorCase(
                error: .corruptedDownloadedFile,
                expectedDescription: "The download looked incomplete, so we cleared it. Tap Retry to start fresh."
            ),
            ErrorCase(error: .storageUnavailable, expectedDescription: "Not enough accessible storage on this device for setup."),
            ErrorCase(
                error: .transferFailed("HTTP 503 Qwen MLX Model"),
                expectedDescription: "Download paused—check your connection and tap Resume."
            )
        ]
        for item in errCases {
            let text = item.error.errorDescription ?? ""
            XCTAssertEqual(text, item.expectedDescription)
            for forbidden in ["Model", "Qwen", "MLX", "HTTP status", "503"] {
                XCTAssertFalse(text.localizedCaseInsensitiveContains(forbidden))
            }
        }
        let baseDir = try makeBaseDirectory()
        let dirURL = try ModelStorageLocator.modelsDirectoryURL(baseDirectory: baseDir)
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: baseDir)
        let resumeURL = try ModelStorageLocator.resumeDataFileURL(tier: .compact2B, baseDirectory: baseDir)
        XCTAssertEqual(dirURL.lastPathComponent, "LiviiModels")
        XCTAssertEqual(modelURL.lastPathComponent, "livii-qwen35-4b-v4-1-mlx-4bit.safetensors")
        XCTAssertEqual(resumeURL.lastPathComponent, "livii-qwen35-4b-v4-1-mlx-4bit.resume")
        XCTAssertEqual(try dirURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
    }

    func testStatePropertiesProgressClampingAndFormattedBytes() throws {
        let sampleURL = try makeBaseDirectory().appendingPathComponent("model.safetensors")
        let stateCases = [
            StateExpectation(
                state: .notDownloaded, progress: 0, isReady: false, isDownloading: false,
                isPaused: false, errorMessage: nil, modelURL: nil
            ),
            StateExpectation(
                state: .downloading(progress: 0.4, bytesWritten: 40, totalBytes: 100), progress: 0.4,
                isReady: false, isDownloading: true, isPaused: false, errorMessage: nil, modelURL: nil
            ),
            StateExpectation(
                state: .paused(progress: 0.65), progress: 0.65, isReady: false, isDownloading: false,
                isPaused: true, errorMessage: nil, modelURL: nil
            ),
            StateExpectation(
                state: .ready(modelURL: sampleURL), progress: 1, isReady: true, isDownloading: false,
                isPaused: false, errorMessage: nil, modelURL: sampleURL
            ),
            StateExpectation(
                state: .failed("Offline"), progress: 0, isReady: false, isDownloading: false,
                isPaused: false, errorMessage: "Offline", modelURL: nil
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
            ClampingCase(written: 50, total: 100, expected: 0.5), ClampingCase(written: 180, total: 100, expected: 1.0),
            ClampingCase(written: 50, total: 0, expected: 0.0)
        ]
        for item in clampingCases {
            XCTAssertEqual(
                LiviiModelDownloadManager.clampedProgress(bytesWritten: item.written, totalBytes: item.total),
                item.expected, accuracy: 0.0001
            )
        }
        let formatCases = [
            FormatCase(written: 800_000_000, total: 1_600_000_000, expected: "800 MB / 1.60 GB"),
            FormatCase(written: 500, total: 0, expected: "500 B")
        ]
        for item in formatCases {
            XCTAssertEqual(
                LiviiModelDownloadManager.formattedByteProgress(bytesWritten: item.written, totalBytes: item.total),
                item.expected
            )
        }
    }

    @MainActor
    func testInitialStateDetectionAndResumableLifecycle() async throws {
        let baseDir = try makeBaseDirectory()
        let transport = MockModelDownloadTransport()
        let resumeBlob = Data("resume-checkpoint-v1".utf8)
        transport.pauseResumeDataToProduce = resumeBlob
        let manager = LiviiModelDownloadManager(
            tier: .compact2B, baseDirectory: baseDir, transport: transport, minimumValidModelBytes: 1
        )
        let destURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: baseDir)
        let resumeURL = try ModelStorageLocator.resumeDataFileURL(tier: .compact2B, baseDirectory: baseDir)
        XCTAssertEqual(manager.state, .notDownloaded)

        manager.startDownload()
        XCTAssertTrue(manager.state.isDownloading)
        transport.emit(.progress(bytesWritten: 800_000_000, totalBytes: 1_600_000_000))
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .downloading(progress: 0.5, bytesWritten: 800_000_000, totalBytes: 1_600_000_000))

        manager.pauseDownload()
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .paused(progress: 0.5))
        XCTAssertEqual(try Data(contentsOf: resumeURL), resumeBlob)

        manager.resumeDownload()
        XCTAssertEqual(transport.startInvocations.last?.resumeData, resumeBlob)
        try Data("complete-livii-weights".utf8).write(to: destURL, options: .atomic)
        transport.emit(.completed(fileURL: destURL))
        await drainMainActorQueue()
        XCTAssertEqual(manager.state, .ready(modelURL: destURL))

        try manager.deleteDownloadedModel()
        XCTAssertEqual(manager.state, .notDownloaded)

        let badURL = try XCTUnwrap(URL(string: "http://huggingface.co/model.safetensors"))
        let badManager = LiviiModelDownloadManager(sourceURL: badURL, baseDirectory: baseDir, transport: transport)
        badManager.startDownload()
        XCTAssertEqual(badManager.state, .failed(ModelDownloadError.insecureURL.localizedDescription))

        let unavailableManager = LiviiModelDownloadManager(fileManager: FailingFileManager(), transport: transport)
        XCTAssertEqual(unavailableManager.state, .failed(ModelDownloadError.storageUnavailable.localizedDescription))
    }

    @MainActor
    func testCorruptedFilePurgeAndInvalidation() async throws {
        let baseDir = try makeBaseDirectory()
        let transport = MockModelDownloadTransport()
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: baseDir)
        let resumeURL = try ModelStorageLocator.resumeDataFileURL(tier: .compact2B, baseDirectory: baseDir)

        try Data("truncated".utf8).write(to: modelURL, options: .atomic)
        let manager = LiviiModelDownloadManager(
            tier: .compact2B, baseDirectory: baseDir, transport: transport, minimumValidModelBytes: 64
        )
        XCTAssertEqual(manager.state, .notDownloaded)
        XCTAssertFalse(FileManager.default.fileExists(atPath: modelURL.path))

        try Data(repeating: 0xAA, count: 64).write(to: modelURL, options: .atomic)
        try Data("resume".utf8).write(to: resumeURL, options: .atomic)
        manager.refreshState()
        XCTAssertEqual(manager.state, .ready(modelURL: modelURL))
        manager.invalidateCorruptedModel()
        XCTAssertEqual(manager.state, .notDownloaded)
        XCTAssertFalse(manager.hasResumeData)
    }
}

final class URLSessionModelDownloadTransportTests: TempDirTestCase {
    override func setUpWithError() throws { try super.setUpWithError(); StubURLProtocol.reset() }
    override func tearDownWithError() throws { StubURLProtocol.reset(); try super.tearDownWithError() }

    private func makeStubTransport(baseDir: URL) -> (URLSessionModelDownloadTransport, URL) {
        let destURL = baseDir.appendingPathComponent("Nested/model.safetensors", isDirectory: false)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return (URLSessionModelDownloadTransport(configuration: config), destURL)
    }

    func testTransportHTTPSStatusCodesAndRedirects() async throws {
        let (transport, destURL) = makeStubTransport(baseDir: try makeBaseDirectory())
        let insecureMsg = ModelDownloadError.insecureURL.localizedDescription
        let emptyMsg = ModelDownloadError.emptyDownloadedFile.localizedDescription
        let httpTarget = try XCTUnwrap(URL(string: "http://example.com/downgraded.bin"))
        let status302 = ModelDownloadError.invalidHTTPStatus(302).localizedDescription
        let cases = [
            TransportStubCase(
                urlString: "HTTPS://example.com/200.bin",
                outcome: .response(statusCode: 200, data: Data("ok".utf8)), expected: .completed(fileURL: destURL)
            ),
            TransportStubCase(
                urlString: "https://example.com/empty.bin", outcome: .response(statusCode: 200, data: Data()),
                expected: .failed(message: emptyMsg, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "https://example.com/redir.bin", outcome: .redirect(to: httpTarget, statusCode: 302),
                expected: .failed(message: status302, resumeData: nil)
            ),
            TransportStubCase(
                urlString: "http://example.com/bad.bin", outcome: nil,
                expected: .failed(message: insecureMsg, resumeData: nil)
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
            if let expected = item.expected {
                XCTAssertEqual(collector.snapshot().last, expected)
            }
        }
        XCTAssertFalse(StubURLProtocol.requestedURLs().contains(httpTarget.absoluteString.lowercased()))
    }

    @MainActor
    func testBackgroundConfigurationAndCoordinatorEvents() {
        XCTAssertEqual(
            URLSessionModelDownloadTransport.backgroundSessionIdentifier(bundleIdentifier: "com.alt.livii"),
            "com.alt.livii.model-download"
        )
        var staticHandlerCalled = false
        LiviiModelDownloadManager.handleBackgroundSessionEvents(identifier: "static.id") {
            staticHandlerCalled = true
        }
        LiviiModelDownloadManager.completeBackgroundSessionEvents(for: "static.id")
        XCTAssertTrue(staticHandlerCalled)
    }
}
