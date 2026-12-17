import Foundation
import XCTest

@testable import OrbitoaApp

final class OrbitoaModelsTests: XCTestCase {
    func testTimeOfDaySectionMetadataAndHourMapping() throws {
        XCTAssertEqual(TimeOfDaySection.allCases, [.anytime, .morning, .day, .evening])
        XCTAssertEqual(TimeOfDaySection.anytime.displayTitle, "ANYTIME")
        XCTAssertEqual(TimeOfDaySection.morning.displayTitle, "MORNING")
        XCTAssertEqual(TimeOfDaySection.day.displayTitle, "DAY")
        XCTAssertEqual(TimeOfDaySection.evening.displayTitle, "EVENING")

        XCTAssertEqual(TimeOfDaySection.anytime.sortOrder, 0)
        XCTAssertEqual(TimeOfDaySection.morning.sortOrder, 1)
        XCTAssertEqual(TimeOfDaySection.day.sortOrder, 2)
        XCTAssertEqual(TimeOfDaySection.evening.sortOrder, 3)

        XCTAssertNil(TimeOfDaySection.anytime.defaultStartHour)
        XCTAssertEqual(TimeOfDaySection.morning.defaultStartHour, 8)
        XCTAssertEqual(TimeOfDaySection.day.defaultStartHour, 12)
        XCTAssertEqual(TimeOfDaySection.evening.defaultStartHour, 18)

        XCTAssertEqual(TimeOfDaySection.section(forHour: nil), .anytime)
        XCTAssertEqual(TimeOfDaySection.section(forHour: -1), .morning)
        XCTAssertEqual(TimeOfDaySection.section(forHour: -24), .morning)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 0), .morning)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 11), .morning)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 12), .day)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 16), .day)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 17), .evening)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 23), .evening)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 24), .evening)
        XCTAssertEqual(TimeOfDaySection.section(forHour: 48), .evening)

        for section in TimeOfDaySection.allCases {
            XCTAssertEqual(section.id, section.rawValue)
            XCTAssertFalse(section.systemImage.isEmpty)
            let data = try JSONEncoder().encode(section)
            let decoded = try JSONDecoder().decode(TimeOfDaySection.self, from: data)
            XCTAssertEqual(decoded, section)
        }
    }

    func testPriorityAndSortOptionEnums() throws {
        XCTAssertEqual(TaskPriority.allCases.map(\.sortOrder), [0, 1, 2])
        XCTAssertEqual(TaskPriority.low.displayName, "Low")
        XCTAssertEqual(TaskPriority.medium.displayName, "Medium")
        XCTAssertEqual(TaskPriority.high.displayName, "High")

        for priority in TaskPriority.allCases {
            XCTAssertEqual(priority.id, priority.rawValue)
            let encoded = try JSONEncoder().encode(priority)
            let decoded = try JSONDecoder().decode(TaskPriority.self, from: encoded)
            XCTAssertEqual(decoded, priority)
        }

        XCTAssertEqual(TaskSortOption.allCases.count, 4)
        for option in TaskSortOption.allCases {
            XCTAssertEqual(option.id, option.rawValue)
            XCTAssertFalse(option.displayName.isEmpty)
            let encoded = try JSONEncoder().encode(option)
            let decoded = try JSONDecoder().decode(TaskSortOption.self, from: encoded)
            XCTAssertEqual(decoded, option)
        }
    }

    func testSoundscapeMoodTrophyCalendarPlanningAndSubscriptionEnums() {
        XCTAssertEqual(SoundscapeKind.allCases.count, 6)
        for soundscape in SoundscapeKind.allCases {
            XCTAssertEqual(soundscape.id, soundscape.rawValue)
            XCTAssertFalse(soundscape.displayName.isEmpty)
            XCTAssertFalse(soundscape.systemImage.isEmpty)
            XCTAssertFalse(soundscape.subtitle.isEmpty)
        }

        XCTAssertEqual(MoodKind.allCases.count, 6)
        for mood in MoodKind.allCases {
            XCTAssertEqual(mood.id, mood.rawValue)
            XCTAssertFalse(mood.displayName.isEmpty)
            XCTAssertFalse(mood.emoji.isEmpty)
            XCTAssertTrue((1...5).contains(mood.energyScore))
            XCTAssertFalse(mood.badgeColor.hexValue.isEmpty)
        }

        XCTAssertEqual(TrophyKind.allCases.count, 8)
        for trophy in TrophyKind.allCases {
            XCTAssertEqual(trophy.id, trophy.rawValue)
            XCTAssertFalse(trophy.title.isEmpty)
            XCTAssertFalse(trophy.subtitle.isEmpty)
            XCTAssertGreaterThanOrEqual(trophy.unlockRequirement, 1)
            XCTAssertEqual(trophy.gradientHexStops.count, 2)
            XCTAssertTrue(trophy.gradientHexStops.allSatisfy { $0.hasPrefix("#") })
        }

        XCTAssertEqual(CalendarProvider.allCases.count, 2)
        for provider in CalendarProvider.allCases {
            XCTAssertEqual(provider.id, provider.rawValue)
            XCTAssertFalse(provider.displayName.isEmpty)
            XCTAssertFalse(provider.systemImage.isEmpty)
        }

        XCTAssertEqual(PlanningStyle.allCases.count, 3)
        for style in PlanningStyle.allCases {
            XCTAssertEqual(style.id, style.rawValue)
            XCTAssertFalse(style.title.isEmpty)
            XCTAssertFalse(style.subtitle.isEmpty)
            XCTAssertFalse(style.emoji.isEmpty)
        }

        XCTAssertFalse(SubscriptionTier.free.isPro)
        XCTAssertTrue(SubscriptionTier.proMonthly.isPro)
        XCTAssertTrue(SubscriptionTier.proAnnual.isPro)
        XCTAssertTrue(SubscriptionTier.proLifetime.isPro)
        for tier in SubscriptionTier.allCases {
            XCTAssertFalse(tier.displayName.isEmpty)
        }
    }

    func testOrbitoaTaskDurationClampingFormattingAndComputedProperties() {
        let clampedTask = OrbitoaTask(title: "Micro step", durationMinutes: 0)
        XCTAssertEqual(clampedTask.durationMinutes, 1)
        XCTAssertEqual(clampedTask.formattedDuration, "1m")
        XCTAssertFalse(clampedTask.isScheduled)
        XCTAssertNil(clampedTask.endTime)
        XCTAssertEqual(clampedTask.completedSubtaskCount, 0)

        let negativeTask = OrbitoaTask(title: "Negative", durationMinutes: -20)
        XCTAssertEqual(negativeTask.durationMinutes, 1)

        XCTAssertEqual(OrbitoaTask(title: "One", durationMinutes: 1).formattedDuration, "1m")
        XCTAssertEqual(OrbitoaTask(title: "Thirty", durationMinutes: 30).formattedDuration, "30m")
        XCTAssertEqual(OrbitoaTask(title: "FiftyNine", durationMinutes: 59).formattedDuration, "59m")
        XCTAssertEqual(OrbitoaTask(title: "Hour", durationMinutes: 60).formattedDuration, "1h")
        XCTAssertEqual(OrbitoaTask(title: "SixtyOne", durationMinutes: 61).formattedDuration, "1h 1m")
        XCTAssertEqual(OrbitoaTask(title: "Ninety", durationMinutes: 90).formattedDuration, "1h 30m")
        XCTAssertEqual(OrbitoaTask(title: "TwoHours", durationMinutes: 120).formattedDuration, "2h")
        XCTAssertEqual(OrbitoaTask(title: "TwoFive", durationMinutes: 125).formattedDuration, "2h 5m")
        XCTAssertEqual(OrbitoaTask(title: "TwoFifteen", durationMinutes: 135).formattedDuration, "2h 15m")

        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let dateOnlyTask = OrbitoaTask(title: "Date only", scheduledDate: start)
        XCTAssertTrue(dateOnlyTask.isScheduled)
        XCTAssertNil(dateOnlyTask.endTime)

        let timeOnlyTask = OrbitoaTask(title: "Time only", startTime: start, durationMinutes: 15)
        XCTAssertTrue(timeOnlyTask.isScheduled)
        XCTAssertEqual(timeOnlyTask.endTime, start.addingTimeInterval(15 * 60))

        timeOnlyTask.durationMinutes = 0
        XCTAssertEqual(timeOnlyTask.formattedDuration, "1m")
        XCTAssertEqual(timeOnlyTask.endTime, start.addingTimeInterval(60))
        let scheduled = OrbitoaTask(
            title: "Focus block", badgeColor: .sky, section: .morning, priority: .high,
            scheduledDate: start, startTime: start, durationMinutes: 45
        )
        scheduled.subtasks = [
            SubTask(title: "Step 1", isCompleted: true, sortOrder: 0, parentTask: scheduled),
            SubTask(title: "Step 2", isCompleted: false, sortOrder: 1, parentTask: scheduled),
            SubTask(title: "Step 3", isCompleted: true, sortOrder: 2, parentTask: scheduled)
        ]

        XCTAssertTrue(scheduled.isScheduled)
        XCTAssertEqual(scheduled.endTime, start.addingTimeInterval(45 * 60))
        XCTAssertEqual(scheduled.completedSubtaskCount, 2)
        XCTAssertEqual(scheduled.badgeColor, .sky)
        XCTAssertEqual(scheduled.section, .morning)
        XCTAssertEqual(scheduled.priority, .high)

        scheduled.badgeColorRaw = "unknown"
        scheduled.sectionRaw = "unknown"
        scheduled.priorityRaw = "unknown"
        XCTAssertEqual(scheduled.badgeColor, .lavender)
        XCTAssertEqual(scheduled.section, .anytime)
        XCTAssertEqual(scheduled.priority, .medium)

        scheduled.badgeColor = .mint
        scheduled.section = .evening
        scheduled.priority = .low
        XCTAssertEqual(scheduled.badgeColorRaw, OrbitoaBadgeColor.mint.rawValue)
        XCTAssertEqual(scheduled.sectionRaw, TimeOfDaySection.evening.rawValue)
        XCTAssertEqual(scheduled.priorityRaw, TaskPriority.low.rawValue)
    }

    func testOrbitoaTaskToggleCompletedAndRescheduleTransitions() throws {
        let completionDate = Date(timeIntervalSince1970: 1_700_050_000)
        let task = OrbitoaTask(title: "Pay my bills")
        XCTAssertFalse(task.isCompleted)
        XCTAssertNil(task.completedAt)

        task.toggleCompleted(at: completionDate)
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.completedAt, completionDate)

        task.toggleCompleted(at: completionDate.addingTimeInterval(60))
        XCTAssertFalse(task.isCompleted)
        XCTAssertNil(task.completedAt)

        let secondCompletion = completionDate.addingTimeInterval(120)
        task.toggleCompleted(at: secondCompletion)
        XCTAssertTrue(task.isCompleted)
        XCTAssertEqual(task.completedAt, secondCompletion)

        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let morningTime = try XCTUnwrap(calendar.date(bySettingHour: 9, minute: 15, second: 0, of: dayStart))
        let dayTime = try XCTUnwrap(calendar.date(bySettingHour: 13, minute: 0, second: 0, of: dayStart))
        let eveningTime = try XCTUnwrap(calendar.date(bySettingHour: 19, minute: 0, second: 0, of: dayStart))

        task.reschedule(to: dayStart, startTime: morningTime)
        XCTAssertTrue(task.isScheduled)
        XCTAssertEqual(task.scheduledDate, dayStart)
        XCTAssertEqual(task.startTime, morningTime)
        XCTAssertEqual(task.section, .morning)

        task.reschedule(to: nil, startTime: dayTime)
        XCTAssertTrue(task.isScheduled)
        XCTAssertNil(task.scheduledDate)
        XCTAssertEqual(task.startTime, dayTime)
        XCTAssertEqual(task.section, .day)

        task.reschedule(to: dayStart, startTime: eveningTime)
        XCTAssertEqual(task.section, .evening)

        task.reschedule(to: dayStart, startTime: eveningTime, section: .day)
        XCTAssertEqual(task.section, .day)

        task.reschedule(to: nil)
        XCTAssertFalse(task.isScheduled)
        XCTAssertNil(task.scheduledDate)
        XCTAssertNil(task.startTime)
        XCTAssertEqual(task.section, .anytime)

        task.reschedule(to: dayStart, section: .evening)
        XCTAssertTrue(task.isScheduled)
        XCTAssertEqual(task.section, .evening)
        let nextDay = dayStart.addingTimeInterval(86_400)
        task.reschedule(to: nextDay)
        XCTAssertTrue(task.isScheduled)
        XCTAssertNil(task.startTime)
        XCTAssertEqual(task.scheduledDate, nextDay)
        XCTAssertEqual(task.section, .evening)
    }

    func testTaskListAndRoutineModelsComputationsAndClamping() {
        let list = TaskList(name: "Errands", emoji: "🛒", badgeColor: .butter, isPinned: true)
        XCTAssertEqual(list.badgeColor, .butter)
        list.badgeColorRaw = "invalid"
        XCTAssertEqual(list.badgeColor, .lavender)
        list.badgeColor = .sage
        XCTAssertEqual(list.badgeColorRaw, OrbitoaBadgeColor.sage.rawValue)

        let routine = RoutineTemplate(title: "Morning", badgeColor: .peach, section: .morning)
        XCTAssertEqual(routine.totalDurationMinutes, 0)
        let zeroStep = RoutineStep(title: "Breathe", durationMinutes: 0, sortOrder: 0, routine: routine)
        let negStep = RoutineStep(title: "Neg", durationMinutes: -4, sortOrder: 0, routine: routine)
        let stretchStep = RoutineStep(title: "Stretch", durationMinutes: 12, sortOrder: 1, routine: routine)
        XCTAssertEqual(zeroStep.durationMinutes, 1)
        XCTAssertEqual(negStep.durationMinutes, 1)
        routine.steps = [zeroStep, stretchStep]
        XCTAssertEqual(routine.totalDurationMinutes, 13)
        zeroStep.durationMinutes = -5
        XCTAssertEqual(routine.totalDurationMinutes, 13)

        routine.badgeColorRaw = "bad"
        routine.sectionRaw = "bad"
        XCTAssertEqual(routine.badgeColor, .lavender)
        XCTAssertEqual(routine.section, .morning)
        routine.badgeColor = .mint
        routine.section = .evening
        XCTAssertEqual(routine.badgeColorRaw, OrbitoaBadgeColor.mint.rawValue)
        XCTAssertEqual(routine.sectionRaw, TimeOfDaySection.evening.rawValue)
    }
}
