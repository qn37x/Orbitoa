import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import NebliiApp

private actor ChatHistoryResetTrackingRuntime: NebliiInferenceRuntime {
    private(set) var resetCount = 0

    func initialize(configuration: NebliiRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [NebliiMessagePart]) async throws -> String { "Neblii organized your day." }
    func resetConversation(systemPrompt: String) async throws { resetCount += 1 }
    func close() async {}
}

final class AICompanionChatHistoryTests: XCTestCase {
    private var tempDirectories: [URL] = []

    override func tearDown() {
        tempDirectories.forEach { try? FileManager.default.removeItem(at: $0) }
        tempDirectories = []
        super.tearDown()
    }

    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("neblii-chathistory-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirectories.append(dir)
        return dir
    }

    @MainActor
    private func makeServiceWithTrackingRuntime() throws -> (NebliiCompanionService, ChatHistoryResetTrackingRuntime) {
        let runtime = ChatHistoryResetTrackingRuntime()
        let modelDir = try makeTempDirectory()
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: modelDir)
        try Data([0x4E, 0x42, 0x4C, 0x49, 0x01, 0x02]).write(to: modelURL)
        let manager = NebliiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: modelDir,
            minimumValidModelBytes: 4
        )
        let caps = NebliiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = NebliiPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: NebliiTaskToolRegistry(),
            observeMemoryWarnings: false, minimumModelBytes: 4
        )
        let service = NebliiCompanionService(downloadManager: manager, engine: engine, deviceCapabilities: caps)
        return (service, runtime)
    }

    @MainActor
    func testMessagesPersistAcrossViewModelRecreation() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: "group.neblii.chatpersist.\(UUID().uuidString)")
        let store1 = ChatHistoryStore(modelContext: container.mainContext)
        let vm1 = AICompanionViewModel(sharedDefaults: defaults, store: store1)

        vm1.draftText = "Pay bills for 20 minutes"
        vm1.sendDraft(existingTasks: [], referenceDate: Date(timeIntervalSince1970: 1_700_000_100))
        XCTAssertEqual(vm1.messages.count, 3)
        let savedSessionID = try XCTUnwrap(vm1.activeSessionID)

        let store2 = ChatHistoryStore(modelContext: container.mainContext)
        let vm2 = AICompanionViewModel(sharedDefaults: defaults, store: store2)
        XCTAssertEqual(vm2.activeSessionID, savedSessionID)
        XCTAssertEqual(vm2.messages.count, 2)
        XCTAssertEqual(vm2.messages[0].role, .user)
        XCTAssertEqual(vm2.messages[0].text, "Pay bills for 20 minutes")
        XCTAssertEqual(vm2.messages[1].role, .assistant)
        XCTAssertFalse(vm2.messages[1].proposals.isEmpty)
    }

    @MainActor
    func testClearChatEmptiesPersistedMessagesAndResetsEngine() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: "group.neblii.chatclear.\(UUID().uuidString)")
        let (service, runtime) = try makeServiceWithTrackingRuntime()
        let modelURL = try XCTUnwrap(service.downloadManager.state.modelURL)
        try await service.engine.prepare(modelURL: modelURL)

        let store = ChatHistoryStore(modelContext: container.mainContext)
        let vm = AICompanionViewModel(sharedDefaults: defaults, companionService: service, store: store)
        vm.draftText = "Do laundry for 30 minutes"
        vm.sendDraft(existingTasks: [])
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<NebliiChatMessage>()), 2)

        vm.clearConversation()
        try await Task.sleep(nanoseconds: 30_000_000)

        XCTAssertEqual(vm.messages.count, 1)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<NebliiChatMessage>()), 0)
        let resets = await runtime.resetCount
        XCTAssertEqual(resets, 1)
    }

    @MainActor
    func testSessionSwitchingNewChatAndDeletingActiveSession() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: "group.neblii.chatswitch.\(UUID().uuidString)")
        let (service, runtime) = try makeServiceWithTrackingRuntime()
        let modelURL = try XCTUnwrap(service.downloadManager.state.modelURL)
        try await service.engine.prepare(modelURL: modelURL)

        let store = ChatHistoryStore(modelContext: container.mainContext)
        let vm = AICompanionViewModel(sharedDefaults: defaults, companionService: service, store: store)
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)

        vm.draftText = "First session task"
        vm.sendDraft(existingTasks: [], referenceDate: t0)
        let firstSession = try XCTUnwrap(vm.chatSessions.first)
        XCTAssertEqual(firstSession.title, "First session task")

        let secondSession = try XCTUnwrap(vm.startNewChat(at: t0.addingTimeInterval(60)))
        XCTAssertEqual(vm.activeSessionID, secondSession.id)
        XCTAssertEqual(vm.chatSessions.count, 2)
        vm.draftText = "Second session task"
        vm.sendDraft(existingTasks: [], referenceDate: t0.addingTimeInterval(120))

        vm.selectSession(firstSession)
        XCTAssertEqual(vm.activeSessionID, firstSession.id)
        XCTAssertEqual(vm.messages.first?.text, "First session task")

        vm.deleteSession(secondSession)
        XCTAssertEqual(vm.activeSessionID, firstSession.id)
        XCTAssertEqual(vm.chatSessions.count, 1)

        vm.deleteSession(firstSession, at: t0.addingTimeInterval(240))
        XCTAssertEqual(vm.chatSessions.count, 1)
        XCTAssertNotEqual(vm.activeSessionID, firstSession.id)
        XCTAssertEqual(vm.messages.count, 1)

        var resets = await runtime.resetCount
        for _ in 0..<80 where resets < 3 {
            try await Task.sleep(nanoseconds: 25_000_000)
            resets = await runtime.resetCount
        }
        XCTAssertGreaterThanOrEqual(resets, 3)

        let drawer = AICompanionHistoryDrawerView(
            sessions: vm.chatSessions, activeSessionID: vm.activeSessionID,
            onNewChat: {}, onSelectSession: { _ in }, onDeleteSession: { _ in }, onClose: {}
        )
        XCTAssertNotNil(drawer.body)
    }
}
