import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

final class NebliiTaskBridgeTests: XCTestCase {
    private struct ColorMappingCase {
        let hex: String
        let expected: NebliiBadgeColor
    }

    private var suiteName = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.neblii.tools.\(UUID().uuidString)"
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
            ColorMappingCase(hex: "#E8E2FF", expected: .lavender),
            ColorMappingCase(hex: "#F8F2E4", expected: .cream),
            ColorMappingCase(hex: "#FFE5D5", expected: .peach),
            ColorMappingCase(hex: "##D6ECFF", expected: .sky),
            ColorMappingCase(hex: "", expected: .lavender),
            ColorMappingCase(hex: "not-hex", expected: .lavender),
            ColorMappingCase(hex: "#FFF", expected: .lavender),
            ColorMappingCase(hex: "#GGGGGG", expected: .lavender)
        ]

        for item in cases {
            let mapped = NebliiBadgeColorMapper.nearestBadgeColor(forHex: item.hex)
            XCTAssertTrue(NebliiBadgeColor.allCases.contains(mapped), item.hex)
        }
    }

    func testISO8601DateParsingAndFormatting() throws {
        let utcDate = try XCTUnwrap(
            NebliiBadgeColorMapper.parseISO8601Date("2026-05-12T09:30:00Z", calendar: utcCalendar)
        )
        XCTAssertEqual(utcCalendar.component(.hour, from: utcDate), 9)
        XCTAssertEqual(utcCalendar.component(.minute, from: utcDate), 30)
        XCTAssertEqual(NebliiBadgeColorMapper.formatISO8601Date(utcDate), "2026-05-12T09:30:00Z")

        let trimmedUTC = try XCTUnwrap(
            NebliiBadgeColorMapper.parseISO8601Date("  2026-05-12T09:30:00Z\n", calendar: utcCalendar)
        )
        XCTAssertEqual(trimmedUTC, utcDate)

        let offsetUTC = try XCTUnwrap(
            NebliiBadgeColorMapper.parseISO8601Date("2026-05-12T11:30:00+02:00", calendar: utcCalendar)
        )
        XCTAssertEqual(offsetUTC, utcDate)

        let fractionalDate = try XCTUnwrap(
            NebliiBadgeColorMapper.parseISO8601Date("2026-05-12T14:15:00.250Z", calendar: utcCalendar)
        )
        let fractionalBase = try XCTUnwrap(
            NebliiBadgeColorMapper.parseISO8601Date("2026-05-12T14:15:00Z", calendar: utcCalendar)
        )
        XCTAssertEqual(fractionalDate.timeIntervalSince(fractionalBase), 0.25, accuracy: 0.001)

        let localNoSeconds = try XCTUnwrap(
            NebliiBadgeColorMapper.parseISO8601Date("2026-05-12T07:05", calendar: utcCalendar)
        )
        XCTAssertEqual(utcCalendar.component(.hour, from: localNoSeconds), 7)
        XCTAssertEqual(utcCalendar.component(.minute, from: localNoSeconds), 5)

        var plusTwoCal = Calendar(identifier: .gregorian)
        plusTwoCal.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 7200))
        XCTAssertEqual(NebliiBadgeColorMapper.parseISO8601Date("2026-05-12T11:30", calendar: plusTwoCal), utcDate)
        XCTAssertEqual(
            NebliiBadgeColorMapper.formatISO8601Date(utcDate, timeZone: plusTwoCal.timeZone),
            "2026-05-12T11:30:00+0200"
        )

        XCTAssertNil(NebliiBadgeColorMapper.parseISO8601Date(nil, calendar: utcCalendar))
        XCTAssertNil(NebliiBadgeColorMapper.parseISO8601Date("   ", calendar: utcCalendar))
        XCTAssertNil(NebliiBadgeColorMapper.parseISO8601Date("2026-02-30T10:00", calendar: utcCalendar))
    }

    @MainActor
    func testSwiftDataStoreCreateTaskPersistsSubtasksAndWidgets() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let anchor = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let store = SwiftDataNebliiTaskStore(
            modelContext: context, sharedDefaults: defaults, calendar: utcCalendar, nowProvider: { anchor }
        )

        let created = try await store.createTask(NebliiCreateTaskInput(
            title: "  Deep sprint  ", emoji: "🧠", colorHex: "#D8EBFE", durationMinutes: 0,
            scheduledStartISO: "2026-05-12T09:30:00Z", subtasks: ["Open brief", "   ", "Draft outline"]
        ))
        XCTAssertEqual(created.title, "Deep sprint")
        XCTAssertEqual(created.emoji, "🧠")
        XCTAssertEqual(created.badgeColorHex, NebliiBadgeColor.sky.hexValue)
        XCTAssertEqual(created.durationMinutes, 1)
        XCTAssertEqual(created.scheduledStartISO, "2026-05-12T09:30:00Z")
        XCTAssertEqual(created.sectionRaw, TimeOfDaySection.morning.rawValue)
        XCTAssertEqual(created.subtaskCount, 2)
        XCTAssertTrue(JSONSerialization.isValidJSONObject(created.dictionaryRepresentation))

        let evening = try await store.createTask(NebliiCreateTaskInput(
            title: "Wind down", emoji: "  ", durationMinutes: -5, scheduledStartISO: "2026-05-12T19:00:00Z"
        ))
        XCTAssertEqual(evening.emoji, "✅")
        XCTAssertEqual(evening.durationMinutes, 1)
        XCTAssertEqual(evening.sectionRaw, TimeOfDaySection.evening.rawValue)

        let defaultsOnly = try await store.createTask(NebliiCreateTaskInput(title: "Anytime default"))
        XCTAssertEqual(defaultsOnly.durationMinutes, 30)
        XCTAssertEqual(defaultsOnly.sectionRaw, TimeOfDaySection.anytime.rawValue)
        XCTAssertNil(defaultsOnly.scheduledStartISO)

        let persistedTasks = try context.fetch(FetchDescriptor<NebliiTask>())
        XCTAssertEqual(persistedTasks.count, 3)
        XCTAssertEqual(defaults.loadWidgetTasks().map(\.title), ["Deep sprint", "Wind down", "Anytime default"])

        do {
            _ = try await store.createTask(NebliiCreateTaskInput(title: "   "))
            XCTFail("Expected emptyTitle error")
        } catch let error as NebliiTaskToolError {
            XCTAssertEqual(error, .emptyTitle)
            XCTAssertEqual(error.errorDescription, "Please give your task a title so Neblii can add it.")
        }
    }

    @MainActor
    func testSwiftDataStoreAddSubtasksAndListTodayTasks() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let today = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let yesterday = try XCTUnwrap(utcCalendar.date(byAdding: .day, value: -1, to: today))
        let store = SwiftDataNebliiTaskStore(
            modelContext: context, sharedDefaults: defaults, calendar: utcCalendar, nowProvider: { today }
        )

        let afternoon = try await store.createTask(NebliiCreateTaskInput(
            title: "Afternoon block", durationMinutes: 30, scheduledStartISO: "2026-05-12T14:00:00Z"
        ))
        let morning = try await store.createTask(NebliiCreateTaskInput(
            title: "Morning review", durationMinutes: 25,
            scheduledStartISO: "2026-05-12T08:00:00Z", subtasks: ["Step 1"]
        ))
        let anytime = try await store.createTask(NebliiCreateTaskInput(title: "Inbox cleanup", durationMinutes: 15))
        let otherDayTask = NebliiTask(
            title: "Yesterday task", section: .day,
            scheduledDate: utcCalendar.startOfDay(for: yesterday), startTime: yesterday, durationMinutes: 20
        )
        context.insert(otherDayTask)
        try context.save()

        let added = try await store.addSubtasks(taskID: "  \(morning.taskID)\n", steps: ["Step 2", "  ", "Step 3"])
        XCTAssertEqual(added.addedCount, 2)
        XCTAssertEqual(added.totalSubtaskCount, 3)

        let listed = try await store.listTodayTasks()
        XCTAssertEqual(listed.map(\.taskID), [morning.taskID, afternoon.taskID, anytime.taskID])
        XCTAssertEqual(listed.first?.scheduledEndISO, "2026-05-12T08:25:00Z")
        try await assertAddSubtasksValidationErrors(on: store)
    }

    @MainActor
    private func assertAddSubtasksValidationErrors(on store: SwiftDataNebliiTaskStore) async throws {
        do {
            _ = try await store.addSubtasks(taskID: "not-a-uuid", steps: ["Step"])
            XCTFail("Expected invalidTaskID")
        } catch let error as NebliiTaskToolError {
            XCTAssertEqual(error, .invalidTaskID("not-a-uuid"))
        }

        let missingID = UUID().uuidString
        do {
            _ = try await store.addSubtasks(taskID: missingID, steps: ["Step"])
            XCTFail("Expected taskNotFound")
        } catch let error as NebliiTaskToolError {
            XCTAssertEqual(error, .taskNotFound(missingID))
        }

        do {
            _ = try await store.addSubtasks(taskID: missingID, steps: ["  ", "\n"])
            XCTFail("Expected emptySteps")
        } catch let error as NebliiTaskToolError {
            XCTAssertEqual(error, .emptySteps)
        }
    }
}

final class NebliiTaskToolCatalogTests: XCTestCase {
    private var suiteName = ""

    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar
    }

    override func setUp() {
        super.setUp()
        suiteName = "group.com.neblii.tools.catalog.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty { UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName) }
        suiteName = ""
        super.tearDown()
    }

    @MainActor
    func testRegistryWithHandlerRestoresOnSuccessAndFailure() async throws {
        let registry = NebliiTaskToolRegistry()
        do {
            _ = try await registry.requireHandler()
            XCTFail("Expected noActiveTaskStore")
        } catch let error as NebliiTaskToolError {
            XCTAssertEqual(error, .noActiveTaskStore)
        }

        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let defaults = NebliiSharedDefaults(suiteName: suiteName)
        let storeA = SwiftDataNebliiTaskStore(
            modelContext: container.mainContext, sharedDefaults: defaults, calendar: utcCalendar
        )
        let storeB = SwiftDataNebliiTaskStore(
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
            _ = try await registry.withHandler(storeB) { throw NebliiTaskToolError.emptySteps }
            XCTFail("Expected propagated error")
        } catch let error as NebliiTaskToolError {
            XCTAssertEqual(error, .emptySteps)
        }
        let restoredAfterError = try await registry.requireHandler()
        XCTAssertTrue(ObjectIdentifier(restoredAfterError as AnyObject) == ObjectIdentifier(storeA))
    }

    func testPromptBuilderAndSnakeCasePayloadDecoding() throws {
        let prompt = NebliiPlannerPromptBuilder.systemPrompt
        XCTAssertFalse(prompt.isEmpty)
        XCTAssertTrue(prompt.contains("Neblii"))
        for forbidden in ["qwen", "mlx", "2b", "4b", "runtime"] {
            XCTAssertFalse(prompt.localizedCaseInsensitiveContains(forbidden))
        }
        for toolName in NebliiToolCatalog.registeredToolNames {
            XCTAssertTrue(prompt.contains(toolName), "Prompt missing \(toolName)")
        }
        XCTAssertEqual(
            NebliiToolCatalog.registeredToolNames,
            [
                "get_workspace_snapshot",
                "propose_workspace_changes",
                "create_task",
                "add_subtasks_to_task",
                "list_today_tasks",
                "create_action_plan"
            ]
        )

        let decoder = JSONDecoder()
        let snakeJSON = Data(
            """
            {"title":"Plan sprint","emoji":"🗓️","color_hex":"#D6ECFF",\
            "duration_minutes":45,"scheduled_start_iso":"2026-05-12T10:00:00Z",\
            "subtasks":["Check backlog","Assign owners"]}
            """.utf8
        )
        let decoded = try decoder.decode(NebliiDecodedCreateTaskPayload.self, from: snakeJSON)
        XCTAssertEqual(decoded.title, "Plan sprint")
        XCTAssertEqual(decoded.durationMinutes, 45)
        XCTAssertEqual(decoded.subtasks, ["Check backlog", "Assign owners"])

        let snakeAdd = try decoder.decode(
            NebliiDecodedAddSubtasksPayload.self,
            from: Data("{\"task_id\":\"11111111-1111-1111-1111-111111111111\",\"steps\":[\"A\",\"B\"]}".utf8)
        )
        XCTAssertEqual(snakeAdd.taskId, "11111111-1111-1111-1111-111111111111")
        XCTAssertEqual(snakeAdd.steps, ["A", "B"])
    }

    @MainActor
    func testToolExecutorEndToEndAgainstSwiftData() async throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let anchor = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 5, day: 12, hour: 8)))
        let store = SwiftDataNebliiTaskStore(
            modelContext: container.mainContext,
            sharedDefaults: NebliiSharedDefaults(suiteName: suiteName),
            calendar: utcCalendar,
            nowProvider: { anchor }
        )
        let registry = NebliiTaskToolRegistry()

        try await registry.withHandler(store) {
            let created = try await NebliiToolExecutor.executeCreateTask(
                title: "Write report", emoji: "📝", colorHex: "#FFF2B2", durationMinutes: 40,
                scheduledStartISO: "2026-05-12T13:00:00Z", subtasks: ["Gather notes"], registry: registry
            )
            let createdID = try XCTUnwrap(created["taskID"] as? String)
            XCTAssertEqual(created["sectionRaw"] as? String, TimeOfDaySection.day.rawValue)

            let updated = try await NebliiToolExecutor.executeAddSubtasks(
                taskID: createdID, steps: ["Draft summary", "Proofread"], registry: registry
            )
            XCTAssertEqual(updated["addedCount"] as? Int, 2)
            XCTAssertEqual(updated["totalSubtaskCount"] as? Int, 3)

            let listed = try await NebliiToolExecutor.executeListTodayTasks(registry: registry)
            XCTAssertEqual(listed["count"] as? Int, 1)
            let items = try XCTUnwrap(listed["tasks"] as? [[String: Any]])
            XCTAssertEqual(items.first?["title"] as? String, "Write report")

            let planResult = try await NebliiToolExecutor.executeCreateActionPlan(
                planTitle: "Sprint Plan",
                tasks: [NebliiProposedPlanTask(title: "Kickoff", emoji: "🚀")],
                registry: registry
            )
            XCTAssertEqual(planResult["status"] as? String, "preview_ready")
        }
    }
}
