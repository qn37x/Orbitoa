import Foundation
import XCTest

@testable import OrbitoaApp

final class ProgressTrophyReadinessTests: XCTestCase {
    @MainActor
    func testEffectiveProgressCountCoversLiveDerivedTrophyKinds() async {
        let viewModel = ProgressViewModel()
        let tasks = [
            OrbitoaTask(title: "Morning Done", section: .morning, isCompleted: true),
            OrbitoaTask(title: "Morning Open", section: .morning, isCompleted: false),
            OrbitoaTask(title: "Day Done", section: .day, isCompleted: true),
            OrbitoaTask(title: "Anytime Open", section: .anytime, isCompleted: false),
            OrbitoaTask(title: "Anytime Done", section: .anytime, isCompleted: true)
        ]
        let sessions = [
            FocusSessionRecord(taskTitle: "Focus", didComplete: true),
            FocusSessionRecord(taskTitle: "Paused", didComplete: false)
        ]
        let reflections = [
            MoodReflection(mood: .calm),
            MoodReflection(mood: .focused)
        ]

        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .ignition, progressCount: 0),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            3
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .earlyBird, progressCount: 0),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            1
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .deepDiver, progressCount: 3),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            3
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .deepDiver, progressCount: 0),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            1
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .mindfulWeek, progressCount: 1),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            2
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .brainDumper, progressCount: 0),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            2
        )
    }

    @MainActor
    func testEffectiveProgressCountCoversStoredProgressTrophyKinds() async {
        let viewModel = ProgressViewModel()
        let tasks = [OrbitoaTask(title: "Morning Done", section: .morning, isCompleted: true)]
        let sessions = [FocusSessionRecord(taskTitle: "Focus", didComplete: true)]
        let reflections = [MoodReflection(mood: .calm)]

        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .routineMaster, progressCount: 3),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            3
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .calendarPro, progressCount: 1),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            1
        )
        XCTAssertEqual(
            viewModel.effectiveProgressCount(
                for: TrophyRecord(kind: .steadyFlame, progressCount: 6),
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            ),
            6
        )
    }

    @MainActor
    func testIsTrophyUnlockReadyExactThresholdBoundaries() async {
        let viewModel = ProgressViewModel()
        let lockedEarlyBird = TrophyRecord(kind: .earlyBird, progressCount: 0, isUnlocked: false)
        let twoMorning = [
            OrbitoaTask(title: "M1", section: .morning, isCompleted: true),
            OrbitoaTask(title: "M2", section: .morning, isCompleted: true)
        ]
        let threeMorning = twoMorning + [OrbitoaTask(title: "M3", section: .morning, isCompleted: true)]
        let fourMorning = threeMorning + [OrbitoaTask(title: "M4", section: .morning, isCompleted: true)]

        XCTAssertFalse(
            viewModel.isTrophyUnlockReady(lockedEarlyBird, tasks: twoMorning, sessions: [], reflections: [])
        )
        XCTAssertTrue(
            viewModel.isTrophyUnlockReady(lockedEarlyBird, tasks: threeMorning, sessions: [], reflections: [])
        )
        XCTAssertTrue(
            viewModel.isTrophyUnlockReady(lockedEarlyBird, tasks: fourMorning, sessions: [], reflections: [])
        )

        let unlockedEarlyBird = TrophyRecord(
            kind: .earlyBird,
            progressCount: 4,
            isUnlocked: true,
            unlockedAt: Date(timeIntervalSince1970: 1_700_050_000)
        )
        XCTAssertFalse(
            viewModel.isTrophyUnlockReady(unlockedEarlyBird, tasks: fourMorning, sessions: [], reflections: [])
        )

        let storedReady = TrophyRecord(kind: .routineMaster, progressCount: 5, isUnlocked: false)
        let storedNotReady = TrophyRecord(kind: .routineMaster, progressCount: 4, isUnlocked: false)
        XCTAssertTrue(viewModel.isTrophyUnlockReady(storedReady, tasks: [], sessions: [], reflections: []))
        XCTAssertFalse(viewModel.isTrophyUnlockReady(storedNotReady, tasks: [], sessions: [], reflections: []))
    }
}
