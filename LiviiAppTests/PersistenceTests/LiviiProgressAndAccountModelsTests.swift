import Foundation
import XCTest

@testable import LiviiApp

final class LiviiProgressAndAccountModelsTests: XCTestCase {
    func testFocusAndMoodModels() {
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

        let profile = UserProfile(displayName: "Alex")
        profile.planningStyle = .structuredRoutines
        profile.preferredSoundscape = .softPiano
        XCTAssertEqual(profile.planningStyleRaw, PlanningStyle.structuredRoutines.rawValue)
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

    func testUserProfileBoundaryTransitions() {
        let profile = UserProfile()
        profile.planningStyleRaw = "unknown"
        profile.preferredSoundscapeRaw = "unknown"
        XCTAssertEqual(profile.planningStyle, .hybridVisual)
        XCTAssertEqual(profile.preferredSoundscape, .lofiBeats)
    }
}
