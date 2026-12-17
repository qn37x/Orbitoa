import Foundation
import SwiftData
import XCTest

#if canImport(LiteRTLM)
@preconcurrency import LiteRTLM
#endif
@testable import OrbitoaApp

final class GemmaTaskBridgeTests: XCTestCase {
    private struct ColorMappingCase {
        let hex: String
        let expected: OrbitoaBadgeColor
    }

    private var suiteName = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.gemmatools.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        suiteName = ""
        super.tearDown()
    }

    func testBadgeColorMapperExactNearestAndInvalidFallback() {
        let cases: [ColorMappingCase] = [
            ColorMappingCase(hex: "#D6ECFF", expected: .sky),
            ColorMappingCase(hex: "d6ecff", expected: .sky),
            ColorMappingCase(hex: " #fff2b2 ", expected: .butter),
            ColorMappingCase(hex: "#DCEFE0", expected: .sage),
            ColorMappingCase(hex: "#D8EBFE", expected: .sky),
            ColorMappingCase(hex: "#FFE1EA", expected: .blush),
            ColorMappingCase(hex: "#D5F6EE", expected: .mint),
            ColorMappingCase(hex: "#DFE7FF", expected: .sky),
            ColorMappingCase(hex: "#FFECC3", expected: .butter),
            ColorMappingCase(hex: "#E8E2FF", expected: .lavender),
            ColorMappingCase(hex: "#F8F2E4", expected: .cream),
            ColorMappingCase(hex: "#FFE5D5", expected: .peach),
            ColorMappingCase(hex: "##D6ECFF", expected: .sky),
            ColorMappingCase(hex: "", expected: .lavender),
            ColorMappingCase(hex: "not-hex", expected: .lavender),
            ColorMappingCase(hex: "#FFF", expected: .lavender),
            ColorMappingCase(hex: "#12345", expected: .lavender),
            ColorMappingCase(hex: "#1234567", expected: .lavender),
            ColorMappingCase(hex: "#0x1234", expected: .lavender),
            ColorMappingCase(hex: "#GGGGGG", expected: .lavender),
            ColorMappingCase(hex: "#12345678", expected: .lavender)
        ]

        for item in cases {
            XCTAssertEqual(GemmaBadgeColorMapper.nearestBadgeColor(forHex: item.hex), item.expected, item.hex)
        }
    }

    func testISO8601DateParsingAndFormatting() throws {
        let utcDate = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T09:30:00Z", calendar: utcCalendar)
        )
        XCTAssertEqual(utcCalendar.component(.hour, from: utcDate), 9)
        XCTAssertEqual(utcCalendar.component(.minute, from: utcDate), 30)
        XCTAssertEqual(GemmaBadgeColorMapper.formatISO8601Date(utcDate), "2026-05-12T09:30:00Z")
        let trimmedUTC = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("  2026-05-12T09:30:00Z\n", calendar: utcCalendar)
        )
        XCTAssertEqual(trimmedUTC, utcDate)
        let offsetUTC = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T11:30:00+02:00", calendar: utcCalendar)
        )
        XCTAssertEqual(offsetUTC, utcDate)

        let fractionalDate = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T14:15:00.250Z", calendar: utcCalendar)
        )
        let fractionalBase = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T14:15:00Z", calendar: utcCalendar)
        )
        XCTAssertEqual(utcCalendar.component(.hour, from: fractionalDate), 14)
        XCTAssertEqual(fractionalDate.timeIntervalSince(fractionalBase), 0.25, accuracy: 0.001)

        let localWithSeconds = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T18:45:10", calendar: utcCalendar)
        )
        XCTAssertEqual(utcCalendar.component(.hour, from: localWithSeconds), 18)
        XCTAssertEqual(utcCalendar.component(.second, from: localWithSeconds), 10)

        let localNoSeconds = try XCTUnwrap(
            GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T07:05", calendar: utcCalendar)
        )
        XCTAssertEqual(utcCalendar.component(.hour, from: localNoSeconds), 7)
        XCTAssertEqual(utcCalendar.component(.minute, from: localNoSeconds), 5)

        var plusTwoCal = Calendar(identifier: .gregorian)
        plusTwoCal.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 7200))
        XCTAssertEqual(GemmaBadgeColorMapper.parseISO8601Date("2026-05-12T11:30", calendar: plusTwoCal), utcDate)
        XCTAssertEqual(
            GemmaBadgeColorMapper.formatISO8601Date(utcDate, timeZone: plusTwoCal.timeZone),
            "2026-05-12T11:30:00+02:00"
        )

        XCTAssertNil(GemmaBadgeColorMapper.parseISO8601Date(nil, calendar: utcCalendar))
        XCTAssertNil(GemmaBadgeColorMapper.parseISO8601Date("   ", calendar: utcCalendar))
        XCTAssertNil(GemmaBadgeColorMapper.parseISO8601Date("2026-02-30T10:00", calendar: utcCalendar))
        XCTAssertNil(GemmaBadgeColorMapper.parseISO8601Date("2026-13-45T99:99", calendar: utcCalendar))
    }

    @MainActor
    func testSwiftDataStoreCreateTaskPersistsSubtasksTrophyAndWidgets() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let anchor = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let store = SwiftDataGemmaTaskStore(
            modelContext: context, sharedDefaults: defaults, calendar: utcCalendar, nowProvider: { anchor }
        )
        context.insert(TrophyRecord(kind: .ignition, progressCount: 2))

        let created = try await store.createTask(GemmaCreateTaskInput(
            title: "  Deep sprint  ", emoji: "🧠", colorHex: "#D8EBFE", durationMinutes: 0,
            scheduledStartISO: "2026-05-12T09:30:00Z", subtasks: ["Open brief", "   ", "Draft outline"]
        ))
        XCTAssertEqual(created.title, "Deep sprint")
        XCTAssertEqual(created.emoji, "🧠")
        XCTAssertEqual(created.badgeColorHex, OrbitoaBadgeColor.sky.hexValue)
        XCTAssertEqual(created.durationMinutes, 1)
        XCTAssertEqual(created.scheduledStartISO, "2026-05-12T09:30:00Z")
        XCTAssertEqual(created.sectionRaw, TimeOfDaySection.morning.rawValue)
        XCTAssertEqual(created.subtaskCount, 2)
        XCTAssertEqual(created.dictionaryRepresentation["durationMinutes"] as? Int, 1)
        XCTAssertEqual(created.dictionaryRepresentation["scheduledStartISO"] as? String, "2026-05-12T09:30:00Z")
        XCTAssertTrue(JSONSerialization.isValidJSONObject(created.dictionaryRepresentation))

        let evening = try await store.createTask(GemmaCreateTaskInput(
            title: "Wind down", emoji: "  ", durationMinutes: -5, scheduledStartISO: "2026-05-12T19:00:00Z"
        ))
        XCTAssertEqual(evening.emoji, "✅")
        XCTAssertEqual(evening.badgeColorHex, OrbitoaBadgeColor.lavender.hexValue)
        XCTAssertEqual(evening.durationMinutes, 1)
        XCTAssertEqual(evening.sectionRaw, TimeOfDaySection.evening.rawValue)

        let defaultsOnly = try await store.createTask(GemmaCreateTaskInput(title: "Anytime default"))
        XCTAssertEqual(defaultsOnly.durationMinutes, 30)
        XCTAssertEqual(defaultsOnly.sectionRaw, TimeOfDaySection.anytime.rawValue)
        XCTAssertNil(defaultsOnly.scheduledStartISO)
        XCTAssertNil(defaultsOnly.dictionaryRepresentation["scheduledStartISO"])

        let persistedTasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(persistedTasks.count, 3)
        let deepSprint = try XCTUnwrap(persistedTasks.first(where: { $0.id.uuidString == created.taskID }))
        XCTAssertEqual(deepSprint.subtasks.map(\.title).sorted(), ["Draft outline", "Open brief"])

        let brainTrophies = try context.fetch(FetchDescriptor<TrophyRecord>()).filter { $0.kind == .brainDumper }
        XCTAssertEqual(brainTrophies.count, 1)
        XCTAssertEqual(brainTrophies.first?.progressCount, 3)
        XCTAssertEqual(defaults.loadWidgetTasks().map(\.title), ["Deep sprint", "Wind down", "Anytime default"])

        do {
            _ = try await store.createTask(GemmaCreateTaskInput(title: "   "))
            XCTFail("Expected emptyTitle error")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .emptyTitle)
            XCTAssertEqual(error.errorDescription, "Please give your task a title so Orbitoa can add it.")
        }
    }

    @MainActor
    func testSwiftDataStoreAddSubtasksAndListTodayTasks() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let today = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let yesterday = try XCTUnwrap(utcCalendar.date(byAdding: .day, value: -1, to: today))
        let store = SwiftDataGemmaTaskStore(
            modelContext: context, sharedDefaults: defaults, calendar: utcCalendar, nowProvider: { today }
        )

        let afternoon = try await store.createTask(GemmaCreateTaskInput(
            title: "Afternoon block", durationMinutes: 30, scheduledStartISO: "2026-05-12T14:00:00Z"
        ))
        let morning = try await store.createTask(GemmaCreateTaskInput(
            title: "Morning review", durationMinutes: 25,
            scheduledStartISO: "2026-05-12T08:00:00Z", subtasks: ["Step 1"]
        ))
        let anytime = try await store.createTask(
            GemmaCreateTaskInput(title: "Inbox cleanup", durationMinutes: 15)
        )
        let otherDayTask = OrbitoaTask(
            title: "Yesterday task", section: .day,
            scheduledDate: utcCalendar.startOfDay(for: yesterday), startTime: yesterday, durationMinutes: 20
        )
        context.insert(otherDayTask)
        try context.save()

        let added = try await store.addSubtasks(taskID: "  \(morning.taskID)\n", steps: ["Step 2", "  ", "Step 3"])
        XCTAssertEqual(added.addedCount, 2)
        XCTAssertEqual(added.totalSubtaskCount, 3)
        XCTAssertTrue(JSONSerialization.isValidJSONObject(added.dictionaryRepresentation))
        let anytimeAdded = try await store.addSubtasks(taskID: anytime.taskID, steps: ["First step"])
        XCTAssertEqual(anytimeAdded.addedCount, 1)
        XCTAssertEqual(anytimeAdded.totalSubtaskCount, 1)

        let allTasks = try context.fetch(FetchDescriptor<OrbitoaTask>())
        let updatedMorning = try XCTUnwrap(allTasks.first(where: { $0.id.uuidString == morning.taskID }))
        XCTAssertEqual(updatedMorning.subtasks.map(\.sortOrder).sorted(), [0, 1, 2])
        let updatedAnytime = try XCTUnwrap(allTasks.first(where: { $0.id.uuidString == anytime.taskID }))
        XCTAssertEqual(updatedAnytime.subtasks.map(\.sortOrder), [0])
        updatedAnytime.isCompleted = true
        try context.save()

        let listed = try await store.listTodayTasks()
        XCTAssertEqual(listed.map(\.taskID), [morning.taskID, afternoon.taskID, anytime.taskID])
        XCTAssertEqual(listed.first?.scheduledEndISO, "2026-05-12T08:25:00Z")
        XCTAssertNil(listed.last?.scheduledStartISO)
        XCTAssertNil(listed.last?.dictionaryRepresentation["scheduledStartISO"])
        XCTAssertNil(listed.last?.dictionaryRepresentation["scheduledEndISO"])
        XCTAssertEqual(listed.last?.isCompleted, true)
        XCTAssertTrue(JSONSerialization.isValidJSONObject(["tasks": listed.map(\.dictionaryRepresentation)]))
        XCTAssertEqual(defaults.loadWidgetTasks().map(\.title), ["Morning review", "Afternoon block", "Inbox cleanup"])

        try await assertAddSubtasksValidationErrors(on: store)
    }

    @MainActor
    private func assertAddSubtasksValidationErrors(on store: SwiftDataGemmaTaskStore) async throws {
        do {
            _ = try await store.addSubtasks(taskID: "not-a-uuid", steps: ["Step"])
            XCTFail("Expected invalidTaskID")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .invalidTaskID("not-a-uuid"))
            XCTAssertEqual(error.errorDescription, "Orbitoa couldn't recognize that task.")
        }

        let missingID = UUID().uuidString
        do {
            _ = try await store.addSubtasks(taskID: missingID, steps: ["Step"])
            XCTFail("Expected taskNotFound")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .taskNotFound(missingID))
            XCTAssertEqual(error.errorDescription, "Orbitoa couldn't find that task in your plan.")
        }

        do {
            _ = try await store.addSubtasks(taskID: missingID, steps: ["  ", "\n"])
            XCTFail("Expected emptySteps")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .emptySteps)
            XCTAssertEqual(error.errorDescription, "Add at least one step so Orbitoa can break this task down.")
        }
        XCTAssertEqual(
            GemmaTaskToolError.persistenceFailed("disk full").errorDescription,
            "Orbitoa couldn't save your task changes right now. Please try again."
        )
    }
}

final class GemmaTaskToolCatalogTests: XCTestCase {
    private var suiteName = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.gemmatools.catalog.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testRegistryWithHandlerRestoresOnSuccessAndFailure() async throws {
        let registry = GemmaTaskToolRegistry()
        do {
            _ = try await registry.requireHandler()
            XCTFail("Expected noActiveTaskStore")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .noActiveTaskStore)
            XCTAssertEqual(error.errorDescription, "Orbitoa couldn't connect to your task list right now.")
        }

        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        let storeA = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext, sharedDefaults: defaults, calendar: utcCalendar
        )
        let storeB = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext, sharedDefaults: defaults, calendar: utcCalendar
        )

        await registry.setHandler(storeA)
        let successValue = try await registry.withHandler(storeB) {
            let active = try await registry.requireHandler()
            return ObjectIdentifier(active as AnyObject) == ObjectIdentifier(storeB)
        }
        XCTAssertTrue(successValue)
        let restoredAfterSuccess = try await registry.requireHandler()
        XCTAssertTrue(ObjectIdentifier(restoredAfterSuccess as AnyObject) == ObjectIdentifier(storeA))

        do {
            _ = try await registry.withHandler(storeB) { throw GemmaTaskToolError.emptySteps }
            XCTFail("Expected propagated error")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .emptySteps)
        }
        let restoredAfterError = try await registry.requireHandler()
        XCTAssertTrue(ObjectIdentifier(restoredAfterError as AnyObject) == ObjectIdentifier(storeA))

        await registry.setHandler(nil)
        let clearedHandler = await registry.currentHandler()
        XCTAssertNil(clearedHandler)
        _ = try? await registry.withHandler(storeB) { throw GemmaTaskToolError.emptyTitle }
        let restoredToNil = await registry.currentHandler()
        XCTAssertNil(restoredToNil)
    }

    func testPromptBuilderAndSnakeCasePayloadDecoding() throws {
        let prompt = GemmaPlannerPromptBuilder.systemPrompt
        XCTAssertFalse(prompt.isEmpty)
        XCTAssertFalse(prompt.contains("<|think|>"))
        XCTAssertTrue(prompt.contains("Orbitoa"))
        XCTAssertFalse(prompt.localizedCaseInsensitiveContains("gemma"))
        XCTAssertFalse(prompt.localizedCaseInsensitiveContains("litert"))
        XCTAssertFalse(prompt.localizedCaseInsensitiveContains("2b"))
        XCTAssertFalse(prompt.localizedCaseInsensitiveContains("runtime"))
        for toolName in GemmaToolCatalog.registeredToolNames {
            XCTAssertTrue(prompt.contains(toolName), "Prompt missing \(toolName)")
        }
        XCTAssertEqual(GemmaToolCatalog.registeredToolNames, ["create_task", "add_subtasks_to_task", "list_today_tasks"])

        let decoder = JSONDecoder()
        let snakeJSON = Data(
            """
            {"title":"Plan sprint","emoji":"🗓️","color_hex":"#D6ECFF",\
            "duration_minutes":45,"scheduled_start_iso":"2026-05-12T10:00:00Z",\
            "subtasks":["Check backlog","Assign owners"]}
            """.utf8
        )
        let decoded = try decoder.decode(GemmaDecodedCreateTaskPayload.self, from: snakeJSON)
        XCTAssertEqual(decoded.title, "Plan sprint")
        XCTAssertEqual(decoded.emoji, "🗓️")
        XCTAssertEqual(decoded.colorHex, "#D6ECFF")
        XCTAssertEqual(decoded.durationMinutes, 45)
        XCTAssertEqual(decoded.scheduledStartISO, "2026-05-12T10:00:00Z")
        XCTAssertEqual(decoded.subtasks, ["Check backlog", "Assign owners"])

        let camelJSON = Data(
            """
            {"title":"Call","colorHex":"#FFE0E9","durationMinutes":15,"scheduledStartIso":"2026-05-12T11:00:00Z"}
            """.utf8
        )
        let camel = try decoder.decode(GemmaDecodedCreateTaskPayload.self, from: camelJSON)
        XCTAssertEqual(camel.colorHex, "#FFE0E9")
        XCTAssertEqual(camel.durationMinutes, 15)
        XCTAssertEqual(camel.scheduledStartISO, "2026-05-12T11:00:00Z")

        let defaultsJSON = Data("{\"title\":\"Minimal\",\"scheduledStartISO\":\"2026-05-12T12:00:00Z\"}".utf8)
        let minimal = try decoder.decode(GemmaDecodedCreateTaskPayload.self, from: defaultsJSON)
        XCTAssertEqual(minimal.emoji, "✅")
        XCTAssertEqual(minimal.colorHex, "#E8E2FF")
        XCTAssertEqual(minimal.durationMinutes, 30)
        XCTAssertEqual(minimal.scheduledStartISO, "2026-05-12T12:00:00Z")
        XCTAssertNil(minimal.subtasks)

        let explicitNullJSON = Data("{\"title\":\"Minimal\",\"scheduled_start_iso\":null,\"subtasks\":null}".utf8)
        let explicitNull = try decoder.decode(GemmaDecodedCreateTaskPayload.self, from: explicitNullJSON)
        XCTAssertEqual(explicitNull.title, "Minimal")
        XCTAssertNil(explicitNull.scheduledStartISO)
        XCTAssertNil(explicitNull.subtasks)

        let snakeAdd = try decoder.decode(
            GemmaDecodedAddSubtasksPayload.self,
            from: Data("{\"task_id\":\"11111111-1111-1111-1111-111111111111\",\"steps\":[\"A\",\"B\"]}".utf8)
        )
        XCTAssertEqual(snakeAdd.taskId, "11111111-1111-1111-1111-111111111111")
        XCTAssertEqual(snakeAdd.steps, ["A", "B"])
        let upperAdd = try decoder.decode(
            GemmaDecodedAddSubtasksPayload.self, from: Data("{\"taskID\":\"id-2\",\"steps\":[\"C\"]}".utf8)
        )
        XCTAssertEqual(upperAdd.taskId, "id-2")
        let camelAdd = try decoder.decode(
            GemmaDecodedAddSubtasksPayload.self, from: Data("{\"taskId\":\"id-3\",\"steps\":[\"D\"]}".utf8)
        )
        XCTAssertEqual(camelAdd.taskId, "id-3")
        XCTAssertThrowsError(try decoder.decode(GemmaDecodedCreateTaskPayload.self, from: Data("{}".utf8)))
        XCTAssertThrowsError(try decoder.decode(GemmaDecodedAddSubtasksPayload.self, from: Data("{\"steps\":[\"S\"]}".utf8)))
        XCTAssertThrowsError(try decoder.decode(GemmaDecodedAddSubtasksPayload.self, from: Data("{\"taskId\":\"id\"}".utf8)))
    }

    @MainActor
    func testToolExecutorEndToEndAgainstSwiftData() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let anchor = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let store = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext,
            sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar,
            nowProvider: { anchor }
        )
        let registry = GemmaTaskToolRegistry()
        do {
            _ = try await GemmaToolExecutor.executeListTodayTasks(registry: registry)
            XCTFail("Expected noActiveTaskStore")
        } catch let error as GemmaTaskToolError {
            XCTAssertEqual(error, .noActiveTaskStore)
        }

        try await registry.withHandler(store) {
            let created = try await GemmaToolExecutor.executeCreateTask(
                title: "Write report", emoji: "📝", colorHex: "#FFF2B2", durationMinutes: 40,
                scheduledStartISO: "2026-05-12T13:00:00Z", subtasks: ["Gather notes"], registry: registry
            )
            let createdID = try XCTUnwrap(created["taskID"] as? String)
            XCTAssertEqual(created["sectionRaw"] as? String, TimeOfDaySection.day.rawValue)

            let defaultCreated = try await GemmaToolExecutor.executeCreateTask(title: "Quick note", registry: registry)
            XCTAssertEqual(defaultCreated["emoji"] as? String, "✅")
            XCTAssertEqual(defaultCreated["badgeColorHex"] as? String, "#E8E2FF")
            XCTAssertEqual(defaultCreated["durationMinutes"] as? Int, 30)

            let updated = try await GemmaToolExecutor.executeAddSubtasks(
                taskID: createdID, steps: ["Draft summary", "Proofread"], registry: registry
            )
            XCTAssertEqual(updated["addedCount"] as? Int, 2)
            XCTAssertEqual(updated["totalSubtaskCount"] as? Int, 3)

            let listed = try await GemmaToolExecutor.executeListTodayTasks(registry: registry)
            XCTAssertEqual(listed["count"] as? Int, 2)
            let items = try XCTUnwrap(listed["tasks"] as? [[String: Any]])
            XCTAssertEqual(items.first?["title"] as? String, "Write report")
            XCTAssertEqual(items.first?["subtaskCount"] as? Int, 3)
        }
    }

    #if canImport(LiteRTLM)
    @MainActor
    func testLiteRTLMToolManagerSchemaAndExecutionEndToEnd() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let anchor = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let store = SwiftDataGemmaTaskStore(
            modelContext: container.mainContext, sharedDefaults: OrbitoaSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar, nowProvider: { anchor }
        )

        try await GemmaTaskToolRegistry.shared.withHandler(store) {
            let manager = ToolManager(tools: GemmaToolCatalog.makeTools())
            let description = String(describing: manager.getToolsDescription())
            XCTAssertTrue(description.contains("create_task"))
            XCTAssertTrue(description.contains("add_subtasks_to_task"))
            XCTAssertTrue(description.contains("list_today_tasks"))

            _ = try await manager.execute(
                name: "create_task",
                arguments: [
                    "title": "Evening stretch", "emoji": "🧘", "color_hex": "#D7F5EE",
                    "duration_minutes": 20, "scheduled_start_iso": "2026-05-12T19:00:00Z",
                    "subtasks": ["Mat out"]
                ]
            )
            _ = try await manager.execute(name: "create_task", arguments: ["title": "Minimal"])
            let createdTasks = try await store.listTodayTasks()
            let stretchTask = try XCTUnwrap(createdTasks.first(where: { $0.title == "Evening stretch" }))

            _ = try await manager.execute(
                name: "add_subtasks_to_task",
                arguments: ["task_id": stretchTask.taskID, "steps": ["Breathe", "Cooldown"]]
            )
            let listOutput = try await manager.execute(name: "list_today_tasks", arguments: [:])
            let listText = String(describing: listOutput)
            XCTAssertTrue(listText.contains("Evening stretch"))
            XCTAssertTrue(listText.contains("Minimal"))

            let finalTasks = try await store.listTodayTasks()
            let updated = try XCTUnwrap(finalTasks.first(where: { $0.taskID == stretchTask.taskID }))
            XCTAssertEqual(updated.subtaskCount, 3)
            XCTAssertEqual(updated.sectionRaw, TimeOfDaySection.evening.rawValue)
        }
    }
    #endif
}
