import Foundation
import XCTest

@testable import OrbitoaApp

final class OrbitoaProgressAndAccountModelsTests: XCTestCase {
    func testFocusMoodAndTrophyModels() {
        let zeroSession = FocusSessionRecord(
            taskTitle: "Quick",
            plannedMinutes: 0,
            elapsedSeconds: -10,
            soundscape: .rainOnWindow
        )
        XCTAssertEqual(zeroSession.plannedMinutes, 1)
        XCTAssertEqual(zeroSession.elapsedSeconds, 0)
        XCTAssertEqual(zeroSession.completionRatio, 0.0, accuracy: 0.0001)
        XCTAssertEqual(zeroSession.soundscape, .rainOnWindow)

        let halfSession = FocusSessionRecord(
            taskTitle: "Write",
            plannedMinutes: 10,
            elapsedSeconds: 300
        )
        XCTAssertEqual(halfSession.completionRatio, 0.5, accuracy: 0.0001)

        let overSession = FocusSessionRecord(
            taskTitle: "Overflow",
            plannedMinutes: 5,
            elapsedSeconds: 900
        )
        XCTAssertEqual(overSession.completionRatio, 1.0, accuracy: 0.0001)

        let defaultMood = MoodReflection(mood: .energized)
        XCTAssertEqual(defaultMood.energyLevel, MoodKind.energized.energyScore)
        let lowMood = MoodReflection(mood: .tired, energyLevel: 0)
        XCTAssertEqual(lowMood.energyLevel, 1)
        let highMood = MoodReflection(mood: .calm, energyLevel: 99)
        XCTAssertEqual(highMood.energyLevel, 5)

        let trophy = TrophyRecord(kind: .earlyBird, progressCount: -3)
        XCTAssertEqual(trophy.progressCount, 0)
        XCTAssertEqual(trophy.progressFraction, 0.0, accuracy: 0.0001)
        XCTAssertFalse(trophy.isUnlocked)
        XCTAssertFalse(trophy.incrementProgress(by: 0))
        XCTAssertFalse(trophy.incrementProgress(by: -2))
        XCTAssertFalse(trophy.incrementProgress(by: 2))
        XCTAssertEqual(trophy.progressFraction, 2.0 / 3.0, accuracy: 0.0001)

        let unlockDate = Date(timeIntervalSince1970: 1_700_100_000)
        XCTAssertTrue(trophy.incrementProgress(by: 1, at: unlockDate))
        XCTAssertTrue(trophy.isUnlocked)
        XCTAssertEqual(trophy.unlockedAt, unlockDate)
        XCTAssertEqual(trophy.progressFraction, 1.0, accuracy: 0.0001)
        XCTAssertFalse(trophy.incrementProgress(by: 1))
        XCTAssertEqual(trophy.progressCount, 4)
    }

    func testCalendarAndUserProfileModels() {
        let calendarConn = CalendarConnection(
            provider: .googleCalendar,
            accountEmail: "user@example.com",
            calendarIdentifier: "cal-1",
            calendarTitle: "Work"
        )
        XCTAssertEqual(calendarConn.provider, .googleCalendar)
        calendarConn.providerRaw = "unknown"
        XCTAssertEqual(calendarConn.provider, .appleEventKit)

        let profile = UserProfile(currentStreakDays: -2, longestStreakDays: 1)
        XCTAssertEqual(profile.currentStreakDays, 0)
        XCTAssertEqual(profile.longestStreakDays, 1)
        profile.recordStreakDay()
        XCTAssertEqual(profile.currentStreakDays, 1)
        XCTAssertEqual(profile.longestStreakDays, 1)
        profile.recordStreakDay()
        XCTAssertEqual(profile.currentStreakDays, 2)
        XCTAssertEqual(profile.longestStreakDays, 2)

        profile.planningStyle = .structuredRoutines
        profile.subscriptionTier = .proAnnual
        profile.preferredSoundscape = .softPiano
        XCTAssertEqual(profile.planningStyleRaw, PlanningStyle.structuredRoutines.rawValue)
        XCTAssertEqual(profile.subscriptionTierRaw, SubscriptionTier.proAnnual.rawValue)
        XCTAssertEqual(profile.preferredSoundscapeRaw, SoundscapeKind.softPiano.rawValue)
    }

    func testFocusAndMoodBoundaryClampingAndFallbacks() {
        XCTAssertEqual(MoodKind.tired.energyScore, 1)
        XCTAssertEqual(MoodKind.overwhelmed.energyScore, 2)
        XCTAssertEqual(MoodKind.calm.energyScore, 3)
        XCTAssertEqual(MoodKind.grateful.energyScore, 4)
        XCTAssertEqual(MoodKind.focused.energyScore, 4)
        XCTAssertEqual(MoodKind.energized.energyScore, 5)

        let negativeSession = FocusSessionRecord(
            taskTitle: "Negative plan",
            plannedMinutes: -5,
            elapsedSeconds: 30
        )
        XCTAssertEqual(negativeSession.plannedMinutes, 1)
        XCTAssertEqual(negativeSession.completionRatio, 0.5, accuracy: 0.0001)

        let exactSession = FocusSessionRecord(
            taskTitle: "Exact",
            plannedMinutes: 2,
            elapsedSeconds: 120
        )
        XCTAssertEqual(exactSession.completionRatio, 1.0, accuracy: 0.0001)

        exactSession.soundscapeRaw = "invalid"
        XCTAssertEqual(exactSession.soundscape, .silence)
        exactSession.soundscape = .brownNoise
        XCTAssertEqual(exactSession.soundscapeRaw, SoundscapeKind.brownNoise.rawValue)

        exactSession.plannedMinutes = 0
        exactSession.elapsedSeconds = -5
        XCTAssertEqual(exactSession.completionRatio, 0.0, accuracy: 0.0001)

        let negativeMood = MoodReflection(mood: .calm, energyLevel: -3)
        XCTAssertEqual(negativeMood.energyLevel, 1)
        let sixMood = MoodReflection(mood: .calm, energyLevel: 6)
        XCTAssertEqual(sixMood.energyLevel, 5)
        for level in 1...5 {
            XCTAssertEqual(MoodReflection(mood: .calm, energyLevel: level).energyLevel, level)
        }

        negativeMood.moodRaw = "unknown"
        XCTAssertEqual(negativeMood.mood, .calm)
        negativeMood.mood = .focused
        XCTAssertEqual(negativeMood.moodRaw, MoodKind.focused.rawValue)
    }

    func testTrophyAndUserProfileBoundaryTransitions() {
        XCTAssertEqual(TrophyKind.ignition.unlockRequirement, 1)
        XCTAssertEqual(TrophyKind.earlyBird.unlockRequirement, 3)
        XCTAssertEqual(TrophyKind.deepDiver.unlockRequirement, 5)
        XCTAssertEqual(TrophyKind.routineMaster.unlockRequirement, 5)
        XCTAssertEqual(TrophyKind.mindfulWeek.unlockRequirement, 7)
        XCTAssertEqual(TrophyKind.brainDumper.unlockRequirement, 10)
        XCTAssertEqual(TrophyKind.calendarPro.unlockRequirement, 1)
        XCTAssertEqual(TrophyKind.steadyFlame.unlockRequirement, 14)

        let ignoredDate = Date(timeIntervalSince1970: 1_700_000_000)
        let lockedWithDate = TrophyRecord(kind: .deepDiver, isUnlocked: false, unlockedAt: ignoredDate)
        XCTAssertNil(lockedWithDate.unlockedAt)

        lockedWithDate.kindRaw = "invalid"
        XCTAssertEqual(lockedWithDate.kind, .ignition)
        lockedWithDate.kind = .steadyFlame
        XCTAssertEqual(lockedWithDate.kindRaw, TrophyKind.steadyFlame.rawValue)

        let trophy = TrophyRecord(kind: .earlyBird)
        XCTAssertFalse(trophy.incrementProgress(by: 0, at: ignoredDate))
        XCTAssertFalse(trophy.incrementProgress(by: -2, at: ignoredDate))
        XCTAssertEqual(trophy.progressCount, 0)
        XCTAssertFalse(trophy.isUnlocked)
        XCTAssertNil(trophy.unlockedAt)

        let unlockDate = Date(timeIntervalSince1970: 1_700_100_000)
        let laterDate = Date(timeIntervalSince1970: 1_700_200_000)
        XCTAssertTrue(trophy.incrementProgress(by: 3, at: unlockDate))
        XCTAssertTrue(trophy.isUnlocked)
        XCTAssertEqual(trophy.unlockedAt, unlockDate)

        XCTAssertFalse(trophy.incrementProgress(by: 2, at: laterDate))
        XCTAssertEqual(trophy.progressCount, 5)
        XCTAssertEqual(trophy.unlockedAt, unlockDate)
        XCTAssertEqual(trophy.progressFraction, 1.0, accuracy: 0.0001)

        trophy.progressCount = -2
        XCTAssertEqual(trophy.progressFraction, 0.0, accuracy: 0.0001)

        let profile = UserProfile(currentStreakDays: 5, longestStreakDays: 2)
        XCTAssertEqual(profile.currentStreakDays, 5)
        XCTAssertEqual(profile.longestStreakDays, 5)

        let lagging = UserProfile(currentStreakDays: 1, longestStreakDays: 5)
        lagging.recordStreakDay()
        XCTAssertEqual(lagging.currentStreakDays, 2)
        XCTAssertEqual(lagging.longestStreakDays, 5)

        let tied = UserProfile(currentStreakDays: 3, longestStreakDays: 3)
        tied.recordStreakDay()
        XCTAssertEqual(tied.currentStreakDays, 4)
        XCTAssertEqual(tied.longestStreakDays, 4)

        tied.currentStreakDays = -3
        tied.recordStreakDay()
        XCTAssertEqual(tied.currentStreakDays, 1)

        tied.planningStyleRaw = "unknown"
        tied.subscriptionTierRaw = "unknown"
        tied.preferredSoundscapeRaw = "unknown"
        XCTAssertEqual(tied.planningStyle, .hybridVisual)
        XCTAssertEqual(tied.subscriptionTier, .free)
        XCTAssertEqual(tied.preferredSoundscape, .lofiBeats)
    }
}
