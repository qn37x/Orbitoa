import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class TodayPlannerViewModelTests: XCTestCase {
    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    @MainActor
    func testGroupingSectionCollapseShowCompletedAndNavigation() async throws {
        let calendar = makeUTCGregorianCalendar()
        let refDate = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 13, hour: 15)
        ) ?? Date()

        let viewModel = TodayPlannerViewModel(selectedDate: refDate, calendar: calendar)
        XCTAssertEqual(viewModel.selectedDate, calendar.startOfDay(for: refDate))
        XCTAssertEqual(viewModel.selectedDayTitle, "Tuesday")
        XCTAssertEqual(viewModel.selectedMonthYearTitle, "JANUARY 2026")
        XCTAssertEqual(viewModel.weekDays(today: refDate).count, 7)

        let bills = OrbitoaTask(title: "Pay my bills", section: .anytime, isCompleted: true)
        let morningA = OrbitoaTask(
            title: "Morning routine",
            section: .morning,
            priority: .low,
            scheduledDate: refDate,
            startTime: refDate,
            durationMinutes: 30
        )
        let morningB = OrbitoaTask(
            title: "Deep work",
            section: .morning,
            priority: .high,
            scheduledDate: refDate,
            startTime: refDate.addingTimeInterval(3600),
            durationMinutes: 90
        )
        let eveningTask = OrbitoaTask(
            title: "Wind down",
            section: .evening,
            priority: .medium,
            scheduledDate: refDate,
            startTime: refDate.addingTimeInterval(3 * 3600),
            durationMinutes: 20
        )

        let groups = viewModel.groupedTasks(from: [eveningTask, morningB, morningA, bills])
        XCTAssertEqual(groups.map(\.section), [.anytime, .morning, .evening])
        XCTAssertEqual(groups.first?.id, .anytime)
        XCTAssertEqual(groups[1].tasks.map(\.title), ["Morning routine", "Deep work"])

        viewModel.sortOption = .priority
        let priorityGroups = viewModel.groupedTasks(from: [eveningTask, morningB, morningA, bills])
        XCTAssertEqual(priorityGroups[1].tasks.map(\.title), ["Deep work", "Morning routine"])

        viewModel.showCompleted = false
        let incompleteGroups = viewModel.groupedTasks(from: [eveningTask, morningB, morningA, bills])
        XCTAssertEqual(incompleteGroups.map(\.section), [.morning, .evening])

        XCTAssertTrue(viewModel.isSectionExpanded(.morning))
        viewModel.toggleSection(.morning)
        XCTAssertTrue(viewModel.collapsedSections.contains(.morning))
        XCTAssertFalse(viewModel.isSectionExpanded(.morning))
        viewModel.toggleSection(.morning)
        XCTAssertFalse(viewModel.collapsedSections.contains(.morning))
        XCTAssertTrue(viewModel.isSectionExpanded(.morning))

        viewModel.goToNextWeek()
        XCTAssertEqual(calendar.component(.day, from: viewModel.selectedDate), 20)
        viewModel.goToPreviousWeek()
        XCTAssertEqual(calendar.component(.day, from: viewModel.selectedDate), 13)

        let dec31 = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2025, month: 12, day: 31, hour: 19)
        ) ?? Date()
        viewModel.selectDate(dec31)
        XCTAssertEqual(viewModel.selectedDate, calendar.startOfDay(for: dec31))
        XCTAssertEqual(viewModel.selectedDayTitle, "Wednesday")
        XCTAssertEqual(viewModel.selectedMonthYearTitle, "DECEMBER 2025")

        viewModel.goToToday(today: refDate)
        XCTAssertEqual(viewModel.selectedDate, calendar.startOfDay(for: refDate))
    }

    @MainActor
    func testToggleCompletionTogglesTaskStateAndTimestamp() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let morningTask = OrbitoaTask(title: "Morning stretch", section: .morning)
        let dayTask = OrbitoaTask(title: "Afternoon review", section: .day)
        context.insert(morningTask)
        context.insert(dayTask)
        try context.save()

        let viewModel = TodayPlannerViewModel()
        viewModel.toggleCompletion(for: morningTask, in: context)

        XCTAssertTrue(morningTask.isCompleted)
        XCTAssertNotNil(morningTask.completedAt)

        viewModel.toggleCompletion(for: dayTask, in: context)
        XCTAssertTrue(dayTask.isCompleted)

        viewModel.toggleCompletion(for: morningTask, in: context)
        XCTAssertFalse(morningTask.isCompleted)
        XCTAssertNil(morningTask.completedAt)
    }
}

final class TodayPlannerActionsTests: XCTestCase {
    private var suiteName: String = ""

    override func setUp() {
        super.setUp()
        suiteName = "group.com.orbitoa.todaytests.\(UUID().uuidString)"
    }

    override func tearDown() {
        if !suiteName.isEmpty {
            UserDefaults(suiteName: suiteName)?.removePersistentDomain(forName: suiteName)
        }
        suiteName = ""
        super.tearDown()
    }

    private func makeUTCGregorianCalendar() -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "en_US_POSIX")
        return calendar
    }

    @MainActor
    func testMoveTaskAndScheduleTaskBranches() async throws {
        let calendar = makeUTCGregorianCalendar()
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let day = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 13)
        ) ?? Date()
        let viewModel = TodayPlannerViewModel(selectedDate: day, calendar: calendar)

        let task = OrbitoaTask(title: "Pay my bills", section: .anytime, durationMinutes: 20)
        context.insert(task)
        try context.save()

        viewModel.moveTask(task, toSection: .evening, in: context)
        XCTAssertEqual(task.section, .evening)
        XCTAssertEqual(task.scheduledDate, day)
        XCTAssertEqual(calendar.component(.hour, from: task.startTime ?? day), 18)

        let preservedMorning = calendar.date(bySettingHour: 9, minute: 45, second: 30, of: day)
        task.reschedule(to: day, startTime: preservedMorning, section: .day)
        viewModel.moveTask(task, toSection: .morning, in: context)
        XCTAssertEqual(task.section, .morning)
        XCTAssertEqual(calendar.component(.hour, from: task.startTime ?? day), 9)
        XCTAssertEqual(calendar.component(.minute, from: task.startTime ?? day), 45)
        XCTAssertEqual(calendar.component(.second, from: task.startTime ?? day), 0)

        viewModel.moveTask(task, toSection: .day, in: context)
        XCTAssertEqual(task.section, .day)
        XCTAssertEqual(calendar.component(.hour, from: task.startTime ?? day), 12)

        viewModel.moveTask(task, toSection: .anytime, in: context)
        XCTAssertEqual(task.section, .anytime)
        XCTAssertNil(task.startTime)
        XCTAssertNil(task.scheduledDate)

        viewModel.scheduleTask(task, on: day, startTime: nil, in: context)
        XCTAssertEqual(task.section, .anytime)
        XCTAssertEqual(task.scheduledDate, day)
        XCTAssertNil(task.startTime)

        let slotTime = calendar.date(bySettingHour: 14, minute: 30, second: 45, of: day)
        viewModel.scheduleTask(task, on: day, startTime: slotTime, in: context)
        XCTAssertEqual(task.section, .day)
        XCTAssertEqual(calendar.component(.hour, from: task.startTime ?? day), 14)
        XCTAssertEqual(calendar.component(.minute, from: task.startTime ?? day), 30)
        XCTAssertEqual(calendar.component(.second, from: task.startTime ?? day), 0)

        viewModel.scheduleTask(task, on: day, startTime: nil, in: context)
        XCTAssertEqual(task.section, .day)
        XCTAssertNil(task.startTime)
    }

    @MainActor
    func testMoveToTomorrowWithAndWithoutScheduledDate() async throws {
        let calendar = makeUTCGregorianCalendar()
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let jan31 = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 31)
        ) ?? Date()
        let jan13 = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 13)
        ) ?? Date()
        let viewModel = TodayPlannerViewModel(selectedDate: jan13, calendar: calendar)

        let timedTask = OrbitoaTask(
            title: "Month rollover",
            section: .day,
            scheduledDate: jan31,
            startTime: calendar.date(bySettingHour: 15, minute: 20, second: 0, of: jan31),
            durationMinutes: 45
        )
        let anytimeTask = OrbitoaTask(title: "Backlog", section: .anytime)
        context.insert(timedTask)
        context.insert(anytimeTask)
        try context.save()

        viewModel.moveToTomorrow(timedTask, in: context)
        let feb1 = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 2, day: 1)
        ) ?? Date()
        XCTAssertEqual(timedTask.scheduledDate, feb1)
        XCTAssertEqual(timedTask.section, .day)
        XCTAssertEqual(calendar.component(.day, from: timedTask.startTime ?? jan13), 1)
        XCTAssertEqual(calendar.component(.month, from: timedTask.startTime ?? jan13), 2)
        XCTAssertEqual(calendar.component(.hour, from: timedTask.startTime ?? jan13), 15)
        XCTAssertEqual(calendar.component(.minute, from: timedTask.startTime ?? jan13), 20)

        viewModel.moveToTomorrow(anytimeTask, in: context)
        let jan14 = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 14)
        ) ?? Date()
        XCTAssertEqual(anytimeTask.scheduledDate, jan14)
        XCTAssertNil(anytimeTask.startTime)
        XCTAssertEqual(anytimeTask.section, .anytime)
    }

    @MainActor
    func testReshuffleRemainingZeroOneManyAndRollover() async throws {
        let calendar = makeUTCGregorianCalendar()
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let day = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 13)
        ) ?? Date()
        let nextDay = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 14)
        ) ?? Date()
        let viewModel = TodayPlannerViewModel(selectedDate: day, calendar: calendar)

        let anytimeOnly = OrbitoaTask(title: "Anytime", section: .anytime)
        let taskOne = OrbitoaTask(
            title: "First block",
            section: .evening,
            scheduledDate: day,
            startTime: calendar.date(bySettingHour: 19, minute: 0, second: 0, of: day),
            durationMinutes: 30
        )
        let taskTwo = OrbitoaTask(
            title: "Overflow block",
            section: .evening,
            scheduledDate: day,
            startTime: calendar.date(bySettingHour: 20, minute: 0, second: 0, of: day),
            durationMinutes: 45
        )
        context.insert(anytimeOnly)
        context.insert(taskOne)
        context.insert(taskTwo)
        try context.save()

        let zeroAnchor = calendar.date(bySettingHour: 11, minute: 0, second: 0, of: day) ?? day
        let zeroCount = viewModel.reshuffleRemaining(tasks: [anytimeOnly], from: zeroAnchor, in: context)
        XCTAssertEqual(zeroCount, 0)
        XCTAssertEqual(viewModel.statusMessage, "No remaining timed tasks to reshuffle")

        let oneCount = viewModel.reshuffleRemaining(tasks: [taskOne], from: zeroAnchor, in: context)
        XCTAssertEqual(oneCount, 1)
        XCTAssertEqual(viewModel.statusMessage, "Reshuffled 1 task")
        XCTAssertEqual(taskOne.startTime, zeroAnchor)
        XCTAssertEqual(taskOne.section, .morning)

        let lateAnchor = calendar.date(bySettingHour: 21, minute: 20, second: 0, of: day) ?? day
        let twoCount = viewModel.reshuffleRemaining(
            tasks: [taskOne, taskTwo],
            from: lateAnchor,
            in: context
        )
        XCTAssertEqual(twoCount, 2)
        XCTAssertEqual(viewModel.statusMessage, "Reshuffled 2 tasks")
        XCTAssertEqual(taskOne.scheduledDate, day)
        XCTAssertEqual(taskOne.startTime, lateAnchor)
        XCTAssertEqual(taskOne.section, .evening)
        XCTAssertEqual(taskTwo.scheduledDate, nextDay)
        XCTAssertEqual(taskTwo.startTime, calendar.date(bySettingHour: 8, minute: 0, second: 0, of: nextDay))
        XCTAssertEqual(taskTwo.section, .morning)
    }

    @MainActor
    func testSyncWidgetSnapshotsRoundTripFiltersAndOverwrites() async throws {
        let calendar = makeUTCGregorianCalendar()
        let day = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 13)
        ) ?? Date()
        let otherDay = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 1, day: 14)
        ) ?? Date()
        let viewModel = TodayPlannerViewModel(selectedDate: day, calendar: calendar)

        let earlyTask = OrbitoaTask(
            title: "Morning prep",
            emoji: "☀️",
            badgeColor: .butter,
            section: .morning,
            scheduledDate: day,
            startTime: calendar.date(bySettingHour: 8, minute: 30, second: 0, of: day),
            durationMinutes: 25,
            isCompleted: true
        )
        let anytimeTask = OrbitoaTask(
            title: "Inbox zero",
            emoji: "📥",
            badgeColor: .sky,
            section: .anytime,
            durationMinutes: 15
        )
        let otherDayTask = OrbitoaTask(
            title: "Tomorrow item",
            section: .morning,
            scheduledDate: otherDay,
            startTime: calendar.date(bySettingHour: 9, minute: 0, second: 0, of: otherDay)
        )

        let defaults = OrbitoaSharedDefaults(suiteName: suiteName)
        viewModel.syncWidgetSnapshots(from: [anytimeTask, otherDayTask, earlyTask], defaults: defaults)

        let loaded = defaults.loadWidgetTasks()
        XCTAssertEqual(loaded.count, 2)
        XCTAssertEqual(loaded[0].id, earlyTask.id)
        XCTAssertEqual(loaded[0].title, "Morning prep")
        XCTAssertEqual(loaded[0].emoji, "☀️")
        XCTAssertEqual(loaded[0].badgeColorHex, OrbitoaBadgeColor.butter.hexValue)
        XCTAssertEqual(loaded[0].section, .morning)
        XCTAssertEqual(loaded[0].startTime, earlyTask.startTime)
        XCTAssertEqual(loaded[0].durationMinutes, 25)
        XCTAssertTrue(loaded[0].isCompleted)

        XCTAssertEqual(loaded[1].id, anytimeTask.id)
        XCTAssertEqual(loaded[1].title, "Inbox zero")
        XCTAssertEqual(loaded[1].section, .anytime)
        XCTAssertNil(loaded[1].startTime)
        XCTAssertFalse(loaded[1].isCompleted)

        viewModel.syncWidgetSnapshots(from: [], defaults: defaults)
        XCTAssertTrue(defaults.loadWidgetTasks().isEmpty)
    }

    @MainActor
    func testTodayPlannerHeaderToolbarAndViewInstantiateCleanly() {
        let calendar = makeUTCGregorianCalendar()
        let refDate = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 12, day: 14, hour: 12)
        ) ?? Date()
        let viewModel = TodayPlannerViewModel(selectedDate: refDate, calendar: calendar)
        let header = TodayPlannerHeaderView(
            dayTitle: viewModel.selectedDayTitle,
            monthYearTitle: viewModel.selectedMonthYearTitle,
            weekDays: viewModel.weekDays(today: refDate),
            onSelectDay: { _ in },
            onPreviousWeek: {},
            onNextWeek: {}
        )
        let toolbar = TodayPlannerToolbarContent(
            streakDays: 3,
            sortOption: .chronological,
            showCompleted: true,
            onJumpToToday: {},
            onAddTask: {},
            onSelectSort: { _ in },
            onReshuffle: {},
            onToggleShowCompleted: {},
            onOpenSettings: {}
        )
        let plannerView = TodayPlannerView(viewModel: viewModel)
        XCTAssertEqual(header.dayTitle, "Monday")
        XCTAssertEqual(toolbar.streakDays, 3)
        _ = header.body
        _ = toolbar.body
        _ = plannerView.body
    }

    @MainActor
    func testTodayTaskRowWithSubtasksAndWeekStripInstantiateCleanly() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let calendar = makeUTCGregorianCalendar()
        let refDate = calendar.date(
            from: DateComponents(timeZone: calendar.timeZone, year: 2026, month: 12, day: 14, hour: 10)
        ) ?? Date()
        let task = OrbitoaTask(
            title: "Deep work session",
            section: .morning,
            priority: .high,
            scheduledDate: refDate,
            startTime: refDate,
            durationMinutes: 90
        )
        context.insert(task)
        let subtask = SubTask(title: "Outline architecture", isCompleted: true, sortOrder: 0, parentTask: task)
        context.insert(subtask)
        task.subtasks = [subtask]
        try context.save()

        let row = TodayTaskRowView(
            task: task,
            use24Hour: false,
            onToggleComplete: {},
            onSelect: {}
        )
        let viewModel = TodayPlannerViewModel(selectedDate: refDate, calendar: calendar)
        let strip = TodayWeekStripView(
            days: viewModel.weekDays(today: refDate),
            onSelectDay: { _ in },
            onPreviousWeek: {},
            onNextWeek: {}
        )
        XCTAssertEqual(task.completedSubtaskCount, 1)
        _ = row.body
        _ = strip.body
    }
}
