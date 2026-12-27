import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

final class LiviiPersistenceTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.livii.tests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    func testAppGroupConstantsAndSharedDefaultsRoundTrip() {
        XCTAssertEqual(LiviiAppGroup.identifier, "group.com.livii.shared")
        XCTAssertFalse(LiviiAppGroup.snapshotKey.isEmpty)
        XCTAssertFalse(LiviiAppGroup.focusStateKey.isEmpty)
        XCTAssertNotEqual(LiviiAppGroup.snapshotKey, LiviiAppGroup.focusStateKey)

        let store = LiviiSharedDefaults(suiteName: suiteName)
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())

        let startTime = Date(timeIntervalSince1970: 1_700_000_000)
        let sourceTask = LiviiTask(
            title: "Deep work", emoji: "🧠", badgeColor: .lavender, section: .morning,
            scheduledDate: startTime, startTime: startTime, durationMinutes: 90, isCompleted: false
        )
        let widgetSnapshot = WidgetTaskSnapshot(task: sourceTask)
        XCTAssertEqual(widgetSnapshot.id, sourceTask.id)
        XCTAssertEqual(widgetSnapshot.badgeColorHex, LiviiBadgeColor.lavender.hexValue)
        XCTAssertEqual(widgetSnapshot.durationMinutes, 90)

        store.saveWidgetTasks([widgetSnapshot])
        let loadedTasks = store.loadWidgetTasks()
        XCTAssertEqual(loadedTasks.count, 1)
        XCTAssertEqual(loadedTasks.first, widgetSnapshot)

        let focusSnapshot = FocusActivitySnapshot(
            taskID: sourceTask.id, taskTitle: "Deep work", taskEmoji: "🧠",
            totalSeconds: 1500, remainingSeconds: 1200, isRunning: true,
            soundscape: .lofiBeats, updatedAt: startTime
        )
        store.saveFocusSnapshot(focusSnapshot)
        XCTAssertEqual(store.loadFocusSnapshot(), focusSnapshot)

        store.saveFocusSnapshot(nil)
        XCTAssertNil(store.loadFocusSnapshot())
        XCTAssertEqual(store.loadWidgetTasks().count, 1)
        XCTAssertNil(UserDefaults(suiteName: suiteName)?.data(forKey: LiviiAppGroup.focusStateKey))

        store.saveFocusSnapshot(focusSnapshot)
        store.clearAll()
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())
        XCTAssertNil(UserDefaults(suiteName: suiteName)?.data(forKey: LiviiAppGroup.snapshotKey))
        XCTAssertNil(UserDefaults(suiteName: suiteName)?.data(forKey: LiviiAppGroup.focusStateKey))

        store.saveWidgetTasks([widgetSnapshot])
        XCTAssertEqual(store.loadWidgetTasks().count, 1)
        store.saveWidgetTasks([])
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
    }

    func testSharedDefaultsHandlesCorruptPayloadsSafely() {
        let store = LiviiSharedDefaults(suiteName: suiteName)
        let rawDefaults = UserDefaults(suiteName: suiteName)
        rawDefaults?.set(Data("not-json".utf8), forKey: LiviiAppGroup.snapshotKey)
        rawDefaults?.set(Data("not-json".utf8), forKey: LiviiAppGroup.focusStateKey)

        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())

        rawDefaults?.set(Data("{}".utf8), forKey: LiviiAppGroup.snapshotKey)
        rawDefaults?.set(Data("[]".utf8), forKey: LiviiAppGroup.focusStateKey)
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())
    }

    func testSharedDefaultsClampingAndFallbackSuites() {
        let directZero = WidgetTaskSnapshot(
            id: UUID(), title: "Tiny", emoji: "✅", badgeColorHex: "#8B78FF",
            section: .anytime, startTime: nil, durationMinutes: 0, isCompleted: false
        )
        XCTAssertEqual(directZero.durationMinutes, 1)

        let directNeg = WidgetTaskSnapshot(
            id: UUID(), title: "Neg", emoji: "✅", badgeColorHex: "#8B78FF",
            section: .morning, startTime: nil, durationMinutes: -10, isCompleted: true
        )
        XCTAssertEqual(directNeg.durationMinutes, 1)

        let task = LiviiTask(title: "Mutated", durationMinutes: 10)
        task.durationMinutes = 0
        XCTAssertEqual(WidgetTaskSnapshot(task: task).durationMinutes, 1)

        let clampedFocus = FocusActivitySnapshot(
            taskID: nil, taskTitle: "Sprint", taskEmoji: "⏱️",
            totalSeconds: 0, remainingSeconds: -5, isRunning: false, soundscape: .silence
        )
        XCTAssertEqual(clampedFocus.totalSeconds, 1)
        XCTAssertEqual(clampedFocus.remainingSeconds, 0)

        addTeardownBlock { LiviiSharedDefaults(suiteName: nil).clearAll() }

        let emptySuite = LiviiSharedDefaults(suiteName: "")
        emptySuite.saveWidgetTasks([directZero])
        XCTAssertEqual(emptySuite.loadWidgetTasks().count, 1)
        emptySuite.clearAll()
        XCTAssertTrue(emptySuite.loadWidgetTasks().isEmpty)

        let nilSuite = LiviiSharedDefaults(suiteName: nil)
        nilSuite.saveFocusSnapshot(clampedFocus)
        XCTAssertEqual(nilSuite.loadFocusSnapshot(), clampedFocus)
        nilSuite.clearAll()
        XCTAssertNil(nilSuite.loadFocusSnapshot())
    }

    func testSchemaTypesContainsAllElevenModels() {
        XCTAssertEqual(LiviiModelContainerFactory.schemaTypes.count, 11)
    }

    @MainActor
    func testSeedStoreIsIdempotentAndResetsCleanly() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)

        try LiviiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)

        let tasks = try context.fetch(FetchDescriptor<LiviiTask>())
        let lists = try context.fetch(FetchDescriptor<TaskList>())
        let routines = try context.fetch(FetchDescriptor<RoutineTemplate>())
        let calendars = try context.fetch(FetchDescriptor<CalendarConnection>())
        let profiles = try context.fetch(FetchDescriptor<UserProfile>())

        XCTAssertEqual(tasks.count, 6)
        XCTAssertEqual(lists.count, 3)
        XCTAssertEqual(routines.count, 3)
        XCTAssertEqual(calendars.count, 2)
        XCTAssertEqual(profiles.count, 1)

        let expectedTitles: Set<String> = [
            "Pay my bills",
            "Morning routine",
            "Bike to work",
            "Deep work",
            "Lunch",
            "Do laundry"
        ]
        XCTAssertEqual(Set(tasks.map(\.title)), expectedTitles)

        XCTAssertEqual(profiles.first?.currentStreakDays, 4)
        XCTAssertTrue(routines.allSatisfy { !$0.steps.isEmpty })

        try LiviiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 6)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 3)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 3)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CalendarConnection>()), 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<UserProfile>()), 1)

        context.insert(FocusSessionRecord(taskTitle: "Focus", plannedMinutes: 25))
        context.insert(MoodReflection(mood: .calm))
        let chatSession = LiviiChatSession(title: "Test Chat")
        context.insert(chatSession)
        context.insert(LiviiChatMessage(role: .user, content: "Hello", session: chatSession))
        try context.save()

        try LiviiSeedStore.resetAllData(in: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<FocusSessionRecord>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MoodReflection>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CalendarConnection>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<UserProfile>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiChatMessage>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiChatSession>()), 0)

        try LiviiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 6)
    }

    @MainActor
    func testCascadeDeletesRemoveChildSubtasksAndRoutineSteps() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let parentTask = LiviiTask(title: "Pack bag")
        context.insert(parentTask)
        for (index, title) in ["Laptop", "Water bottle"].enumerated() {
            let subtask = SubTask(title: title, sortOrder: index)
            context.insert(subtask)
            parentTask.subtasks.append(subtask)
        }

        let routine = RoutineTemplate(title: "Reset")
        context.insert(routine)
        for (index, title) in ["Tidy", "Breathe"].enumerated() {
            let step = RoutineStep(title: title, durationMinutes: 5, sortOrder: index)
            context.insert(step)
            routine.steps.append(step)
        }
        try context.save()

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 2)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 2)

        context.delete(parentTask)
        context.delete(routine)
        try context.save()

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 0)
    }

    @MainActor
    func testSeedStorePreservesExistingListsAndChildCountsOnReseed() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let referenceDate = Date(timeIntervalSince1970: 1_700_000_000)

        let customList = TaskList(name: "Custom", emoji: "⭐", badgeColor: .mint)
        context.insert(customList)
        try context.save()

        try LiviiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)

        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 6)
        let initialSubtasks = try context.fetchCount(FetchDescriptor<SubTask>())
        let initialSteps = try context.fetchCount(FetchDescriptor<RoutineStep>())
        XCTAssertGreaterThan(initialSubtasks, 0)
        XCTAssertGreaterThan(initialSteps, 0)

        try LiviiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), initialSubtasks)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), initialSteps)

        context.insert(FocusSessionRecord(taskTitle: "Session", plannedMinutes: 15))
        context.insert(MoodReflection(mood: .focused))
        try context.save()

        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<FocusSessionRecord>()), 0)
        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<MoodReflection>()), 0)

        try LiviiSeedStore.resetAllData(in: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TaskList>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineStep>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<FocusSessionRecord>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MoodReflection>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CalendarConnection>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<UserProfile>()), 0)
    }

    func testSharedDefaultsFallsBackToStandardWhenAppGroupContainerIsUnavailable() {
        addTeardownBlock {
            UserDefaults.standard.removeObject(forKey: LiviiAppGroup.snapshotKey)
            UserDefaults.standard.removeObject(forKey: LiviiAppGroup.focusStateKey)
        }
        UserDefaults.standard.removeObject(forKey: LiviiAppGroup.snapshotKey)
        UserDefaults.standard.removeObject(forKey: LiviiAppGroup.focusStateKey)

        let store = LiviiSharedDefaults(
            suiteName: LiviiAppGroup.identifier,
            appGroupContainerURLProvider: { _ in nil }
        )
        let snapshot = WidgetTaskSnapshot(
            id: UUID(), title: "Standard Fallback", emoji: "🛡️", badgeColorHex: "#8B78FF",
            section: .morning, startTime: nil, durationMinutes: 25, isCompleted: false
        )
        let focus = FocusActivitySnapshot(
            taskID: snapshot.id, taskTitle: "Standard Fallback", taskEmoji: "🛡️",
            totalSeconds: 1500, remainingSeconds: 1500, isRunning: false, soundscape: .silence
        )

        store.saveWidgetTasks([snapshot])
        store.saveFocusSnapshot(focus)

        XCTAssertNotNil(UserDefaults.standard.data(forKey: LiviiAppGroup.snapshotKey))
        XCTAssertNotNil(UserDefaults.standard.data(forKey: LiviiAppGroup.focusStateKey))
        XCTAssertEqual(store.loadWidgetTasks(), [snapshot])
        XCTAssertEqual(store.loadFocusSnapshot(), focus)

        store.clearAll()
        XCTAssertNil(UserDefaults.standard.data(forKey: LiviiAppGroup.snapshotKey))
        XCTAssertNil(UserDefaults.standard.data(forKey: LiviiAppGroup.focusStateKey))
        XCTAssertTrue(store.loadWidgetTasks().isEmpty)
        XCTAssertNil(store.loadFocusSnapshot())
    }

    @MainActor
    func testSeedStoreHandlesDuplicateTaskListNamesAndPendingMutationQueue() throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        context.insert(TaskList(name: "Personal", emoji: "🏡", badgeColor: .lavender))
        context.insert(TaskList(name: "Personal", emoji: "✨", badgeColor: .mint))
        try context.save()

        try LiviiSeedStore.seedIfNeeded(in: context)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<LiviiTask>()), 6)

        let store = LiviiSharedDefaults(suiteName: suiteName)
        let taskID = UUID()
        store.recordPendingTaskCompletion(taskID: taskID, isCompleted: true)
        XCTAssertEqual(store.loadPendingTaskCompletions(), [taskID: true])

        store.setPendingDeepLink("livii://today")
        XCTAssertEqual(store.consumePendingDeepLink(), "livii://today")
        XCTAssertNil(store.consumePendingDeepLink())

        store.clearPendingTaskCompletions()
        XCTAssertTrue(store.loadPendingTaskCompletions().isEmpty)
    }
}
