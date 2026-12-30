import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

private actor XMLToolCallMockRuntime: LiviiInferenceRuntime {
    private(set) var sentParts: [[LiviiMessagePart]] = []
    private var queuedReplies: [String]

    init(replies: [String]) {
        self.queuedReplies = replies
    }

    func initialize(configuration: LiviiRuntimeConfiguration, systemPrompt: String) async throws {
        _ = (configuration, systemPrompt)
    }

    func send(parts: [LiviiMessagePart]) async throws -> String {
        sentParts.append(parts)
        return queuedReplies.isEmpty ? "Done." : queuedReplies.removeFirst()
    }

    func resetConversation(systemPrompt: String) async throws {
        _ = systemPrompt
    }

    func close() async {}
}

final class LiviiContractV41ParityTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    func testToolCatalogMatchesFrozenV41NineToolsAndRestoredOpSignatures() throws {
        let specs = LiviiToolCatalog.makeMLXToolSpecs()
        XCTAssertEqual(specs.count, 9)

        let names = specs.compactMap { ($0["function"] as? [String: Any])?["name"] as? String }
        XCTAssertEqual(names, LiviiToolCatalog.registeredToolNames)
        XCTAssertEqual(
            names,
            [
                "get_workspace_snapshot",
                "propose_workspace_changes",
                "create_task",
                "add_subtasks_to_task",
                "list_today_tasks",
                "create_action_plan",
                "list_calendar_events",
                "propose_calendar_changes",
                "get_weather"
            ]
        )

        let byName = Dictionary(uniqueKeysWithValues: specs.compactMap { spec -> (String, [String: Any])? in
            guard let fn = spec["function"] as? [String: Any], let name = fn["name"] as? String else { return nil }
            return (name, fn)
        })

        let wsParams = try XCTUnwrap((byName["propose_workspace_changes"]?["parameters"] as? [String: Any]))
        let wsProps = try XCTUnwrap(wsParams["properties"] as? [String: [String: Any]])
        let wsOpsDesc = try XCTUnwrap(wsProps["operations_json"]?["description"] as? String)
        XCTAssertTrue(wsOpsDesc.contains("create_list(tempId,name,emoji?,category?)"))
        XCTAssertTrue(wsOpsDesc.contains("update_task(ref,title?,priority?,durationMinutes?,section?)"))
        XCTAssertTrue(wsOpsDesc.contains("convert_to_routine(ref,title?,steps?)"))
        XCTAssertEqual(wsParams["required"] as? [String], ["planTitle", "operations_json"])

        let calParams = try XCTUnwrap((byName["propose_calendar_changes"]?["parameters"] as? [String: Any]))
        let calProps = try XCTUnwrap(calParams["properties"] as? [String: [String: Any]])
        let calOpsDesc = try XCTUnwrap(calProps["operations_json"]?["description"] as? String)
        XCTAssertTrue(
            calOpsDesc.contains("create_event(title,startISO,endISO,calendarRef?,isAllDay?,location?,notes?,recurrence?)")
        )
        XCTAssertTrue(calOpsDesc.contains("link_task(taskRef,eventRef,calendarRef?)"))
        XCTAssertEqual(calParams["required"] as? [String], ["planTitle", "operations_json"])

        let todayProps = try XCTUnwrap(
            (byName["list_today_tasks"]?["parameters"] as? [String: Any])?["properties"] as? [String: Any]
        )
        XCTAssertEqual(Set(todayProps.keys), Set(["startISO", "endISO"]))
    }

    func testMLXAdditionalContextEnforcesEnableThinkingFalse() {
        let compactCtx = LiviiToolCatalog.makeMLXAdditionalContext(for: LiviiModelProfile.qwen35.compact)
        XCTAssertEqual(compactCtx?["enable_thinking"] as? Bool, false)

        let proCtx = LiviiToolCatalog.makeMLXAdditionalContext(for: LiviiModelProfile.qwen35.pro)
        XCTAssertEqual(proCtx?["enable_thinking"] as? Bool, false)

        let noToggleCtx = LiviiToolCatalog.makeMLXAdditionalContext(for: LiviiModelProfile.llama32.compact)
        XCTAssertNil(noToggleCtx)
    }

    func testQwen35NativeXMLToolCallParserSupportsParametersTypesAndJSONFallback() throws {
        let xml = """
        <tool_call>
        <function=list_today_tasks>
        <parameter=startISO>2026-05-12T00:00:00Z</parameter>
        <parameter=endISO>2026-05-12T23:59:59Z</parameter>
        </function>
        </tool_call>
        <tool_call>
        <function=create_task>
        <parameter=title>Review budget</parameter>
        <parameter=durationMinutes>45</parameter>
        <parameter=subtasks>["Check receipts", "Export CSV"]</parameter>
        </function>
        </tool_call>
        """
        let calls = LiviiToolCallParser.parse(from: xml)
        XCTAssertEqual(calls.count, 2)
        XCTAssertEqual(calls[0].name, "list_today_tasks")
        XCTAssertEqual(calls[0].decodedArguments()["startISO"] as? String, "2026-05-12T00:00:00Z")

        XCTAssertEqual(calls[1].name, "create_task")
        let createArgs = calls[1].decodedArguments()
        XCTAssertEqual(createArgs["title"] as? String, "Review budget")
        XCTAssertEqual(createArgs["durationMinutes"] as? Int, 45)
        XCTAssertEqual(createArgs["subtasks"] as? [String], ["Check receipts", "Export CSV"])

        let wsXML = """
        <tool_call>
        <function=propose_workspace_changes>
        <parameter=planTitle>Sort inbox</parameter>
        <parameter=operations_json>[{"op":"complete_task","ref":"T1"}]</parameter>
        </function>
        </tool_call>
        """
        let wsCalls = LiviiToolCallParser.parse(from: wsXML)
        XCTAssertEqual(wsCalls.count, 1)
        XCTAssertEqual(
            wsCalls[0].decodedArguments()["operations_json"] as? String,
            #"[{"op":"complete_task","ref":"T1"}]"#
        )

        let jsonFallback = #"<tool_call>{"name":"get_weather","arguments":{"location":"CDMX"}}</tool_call>"#
        let jsonCalls = LiviiToolCallParser.parse(from: jsonFallback)
        XCTAssertEqual(jsonCalls.count, 1)
        XCTAssertEqual(jsonCalls[0].name, "get_weather")
        XCTAssertEqual(jsonCalls[0].decodedArguments()["location"] as? String, "CDMX")

        XCTAssertTrue(LiviiInferenceResponse.isDegradedReply("<function=get_weather></function>"))
    }

    @MainActor
    func testCanonicalSerializedSchemasForListTodayTasksAndWorkspaceSnapshot() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let anchor = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 9)))

        let workList = TaskList(name: "Work", emoji: "💼", category: "Work", sortOrder: 0)
        context.insert(workList)
        let scheduled = LiviiTask(
            title: "Standup",
            section: .morning,
            scheduledDate: utcCalendar.startOfDay(for: anchor),
            startTime: anchor,
            durationMinutes: 15,
            sortOrder: 0,
            listID: workList.id
        )
        let unscheduled = LiviiTask(
            title: "Read notes",
            section: .anytime,
            durationMinutes: 20,
            sortOrder: 1
        )
        context.insert(scheduled)
        context.insert(unscheduled)
        try context.save()

        let suiteName = "group.com.livii.v41.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = SwiftDataLiviiTaskStore(
            modelContext: context,
            sharedDefaults: LiviiSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar,
            nowProvider: { anchor }
        )
        let registry = LiviiTaskToolRegistry()
        let cal = utcCalendar

        try await registry.withHandler(store) {
            let todayPayload = try await LiviiToolExecutor.executeListTodayTasks(
                now: anchor,
                calendar: cal,
                registry: registry
            )
            XCTAssertEqual(Set(todayPayload.keys), Set(["date", "currentTimeISO", "taskCount", "tasks"]))
            let todayTasks = try XCTUnwrap(todayPayload["tasks"] as? [[String: Any]])
            XCTAssertEqual(todayTasks.count, 2)
            XCTAssertEqual(
                Set(todayTasks[0].keys),
                Set(["ref", "title", "scheduledStartISO", "durationMinutes", "sectionRaw", "isCompleted"])
            )
            XCTAssertEqual(
                Set(todayTasks[1].keys),
                Set(["ref", "title", "durationMinutes", "sectionRaw", "isCompleted"])
            )

            let snapshotPayload = try await LiviiToolExecutor.executeGetWorkspaceSnapshot(
                scope: "active",
                registry: registry
            )
            XCTAssertEqual(Set(snapshotPayload.keys), Set(["listCount", "lists", "taskCount", "tasks"]))
            let snapshotTasks = try XCTUnwrap(snapshotPayload["tasks"] as? [[String: Any]])
            XCTAssertEqual(snapshotTasks.count, 2)
            XCTAssertEqual(
                Set(snapshotTasks[0].keys),
                Set(["ref", "title", "listRef", "durationMinutes", "sectionRaw", "isCompleted"])
            )
            XCTAssertEqual(
                Set(snapshotTasks[1].keys),
                Set(["ref", "title", "durationMinutes", "sectionRaw", "isCompleted"])
            )
        }
    }

    @MainActor
    func testPlannerEngineDispatchesUnparsedQwen35XMLToolCalls() async throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("livii-xml-engine-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: tempDir) }
        let modelURL = tempDir.appendingPathComponent("qwen35.safetensors")
        try Data(repeating: 0x11, count: 128).write(to: modelURL)

        let xmlReply = """
        <tool_call>
        <function=create_task>
        <parameter=title>Call dentist</parameter>
        <parameter=durationMinutes>20</parameter>
        </function>
        </tool_call>
        """
        let runtime = XMLToolCallMockRuntime(replies: [xmlReply])
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let suiteName = "group.com.livii.xml.engine.\(UUID().uuidString)"
        addTeardownBlock { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        let store = SwiftDataLiviiTaskStore(
            modelContext: container.mainContext,
            sharedDefaults: LiviiSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar
        )
        let engine = LiviiPlannerEngine(
            runtime: runtime,
            capabilities: LiviiDeviceCapabilities(physicalMemoryBytes: 8_000_000_000, isSimulator: false),
            observeMemoryWarnings: false,
            minimumModelBytes: 16
        )

        let response = try await engine.send(
            LiviiMultimodalRequest(text: "Remind me to call dentist for 20 minutes"),
            modelURL: modelURL,
            taskStore: store
        )
        XCTAssertEqual(response.createdTasks.count, 1)
        XCTAssertEqual(response.createdTasks.first?.title, "Call dentist")
        XCTAssertFalse(response.replyText.contains("<tool_call"))
    }
}
