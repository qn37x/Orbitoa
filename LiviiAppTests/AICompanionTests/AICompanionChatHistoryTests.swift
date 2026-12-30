import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import LiviiApp

private actor ChatHistoryResetTrackingRuntime: LiviiInferenceRuntime {
    private(set) var resetCount = 0

    func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws {}
    func send(parts: [LiviiMessagePart]) async throws -> String { "Livii organized your day." }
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
            .appendingPathComponent("livii-chathistory-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        tempDirectories.append(dir)
        return dir
    }

    @MainActor
    private func makeServiceWithTrackingRuntime() throws -> (LiviiCompanionService, ChatHistoryResetTrackingRuntime) {
        let runtime = ChatHistoryResetTrackingRuntime()
        let modelDir = try makeTempDirectory()
        let modelURL = try ModelStorageLocator.modelFileURL(tier: .compact2B, baseDirectory: modelDir)
        try Data([0x4E, 0x42, 0x4C, 0x49, 0x01, 0x02]).write(to: modelURL)
        let manager = LiviiModelDownloadManager(
            tier: .compact2B,
            baseDirectory: modelDir,
            minimumValidModelBytes: 4
        )
        let caps = LiviiDeviceCapabilities(physicalMemoryBytes: 8 * 1024 * 1024 * 1024, isSimulator: false)
        let engine = LiviiPlannerEngine(
            runtime: runtime, capabilities: caps, taskToolRegistry: LiviiTaskToolRegistry(),
            observeMemoryWarnings: false, minimumModelBytes: 4
        )
        let service = LiviiCompanionService(downloadManager: manager, engine: engine, deviceCapabilities: caps)
        return (service, runtime)
    }

    @MainActor
    func testMessagesPersistAcrossViewModelRecreation() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: "group.livii.chatpersist.\(UUID().uuidString)")
        let store1 = ChatHistoryStore(modelContext: container.mainContext)
        let vm1 = AICompanionViewModel(sharedDefaults: defaults, store: store1)

        XCTAssertNil(vm1.activeSessionID)
        XCTAssertTrue(vm1.chatSessions.isEmpty)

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
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: "group.livii.chatclear.\(UUID().uuidString)")
        let (service, runtime) = try makeServiceWithTrackingRuntime()
        let modelURL = try XCTUnwrap(service.downloadManager.state.modelURL)
        try await service.engine.prepare(modelURL: modelURL)

        let store = ChatHistoryStore(modelContext: container.mainContext)
        let vm = AICompanionViewModel(sharedDefaults: defaults, companionService: service, store: store)
        vm.draftText = "Do laundry for 30 minutes"
        vm.sendDraft(existingTasks: [])
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<LiviiChatMessage>()), 2)

        vm.clearConversation()
        try await Task.sleep(nanoseconds: 30_000_000)

        XCTAssertEqual(vm.messages.count, 1)
        XCTAssertNil(vm.activeSessionID)
        XCTAssertTrue(vm.chatSessions.isEmpty)
        XCTAssertEqual(try container.mainContext.fetchCount(FetchDescriptor<LiviiChatMessage>()), 0)
        let resets = await runtime.resetCount
        XCTAssertEqual(resets, 1)
    }

    @MainActor
    func testSessionSwitchingNewChatAndDeletingActiveSession() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: "group.livii.chatswitch.\(UUID().uuidString)")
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

        // Opening a new chat without sending any prompt must NOT persist an empty session.
        let deferred = vm.startNewChat(at: t0.addingTimeInterval(60))
        XCTAssertNil(deferred)
        XCTAssertNil(vm.activeSessionID)
        XCTAssertEqual(vm.chatSessions.count, 1)

        vm.draftText = "Second session task"
        vm.sendDraft(existingTasks: [], referenceDate: t0.addingTimeInterval(120))
        XCTAssertEqual(vm.chatSessions.count, 2)
        let secondSession = try XCTUnwrap(vm.chatSessions.first { $0.id != firstSession.id })

        vm.selectSession(firstSession)
        XCTAssertEqual(vm.activeSessionID, firstSession.id)
        XCTAssertEqual(vm.messages.first?.text, "First session task")

        vm.deleteSession(secondSession)
        XCTAssertEqual(vm.activeSessionID, firstSession.id)
        XCTAssertEqual(vm.chatSessions.count, 1)

        vm.deleteSession(firstSession, at: t0.addingTimeInterval(240))
        XCTAssertTrue(vm.chatSessions.isEmpty)
        XCTAssertNil(vm.activeSessionID)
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

    @MainActor
    func testQuickVoiceExchangeBeforeAttachModelContextIsPreservedAndPersisted() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = LiviiSharedDefaults(suiteName: "group.livii.quickvoicepersist.\(UUID().uuidString)")
        let anchor = Date(timeIntervalSince1970: 1_700_000_500)
        let vm = AICompanionViewModel(sharedDefaults: defaults)

        let response = LiviiInferenceResponse(
            replyText: "I added a quick reminder for you.",
            createdTasks: [],
            proposedPlans: [],
            proposedWorkspacePlans: []
        )
        vm.appendQuickVoiceExchange(
            userTranscript: "Remind me to stretch at 3pm",
            response: response,
            referenceDate: anchor
        )
        XCTAssertTrue(vm.hasUserConversation)
        XCTAssertNil(vm.activeSessionID)

        vm.attachModelContextIfNeeded(container.mainContext)

        XCTAssertNotNil(vm.activeSessionID)
        XCTAssertEqual(vm.chatSessions.count, 1)
        XCTAssertTrue(vm.messages.contains { $0.text == "Remind me to stretch at 3pm" })
        XCTAssertTrue(vm.messages.contains { $0.text == "I added a quick reminder for you." })

        let persistedMessages = try container.mainContext.fetch(FetchDescriptor<LiviiChatMessage>())
        XCTAssertEqual(persistedMessages.count, 2)

        let reloadedVM = AICompanionViewModel(
            sharedDefaults: defaults,
            store: ChatHistoryStore(modelContext: container.mainContext)
        )
        XCTAssertEqual(reloadedVM.messages.count, 2)
        XCTAssertEqual(reloadedVM.messages.first?.text, "Remind me to stretch at 3pm")
    }
}
