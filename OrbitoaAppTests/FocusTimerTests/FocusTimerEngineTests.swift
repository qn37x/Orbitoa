import Foundation
import XCTest

@testable import OrbitoaApp

final class FocusTimerEngineTests: XCTestCase {
    func testFormatCountdownCoversAllBoundaryValues() {
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: -15), "00:00")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: -1), "00:00")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 0), "00:00")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 9), "00:09")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 10), "00:10")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 59), "00:59")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 60), "01:00")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 69), "01:09")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 290), "04:50")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 3_599), "59:59")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 3_600), "1:00:00")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 3_609), "1:00:09")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 3_661), "1:01:01")
        XCTAssertEqual(FocusTimerEngine.formatCountdown(seconds: 10_800), "3:00:00")
    }

    func testStateClampingProgressAndPlannedMinutes() {
        let zeroTotal = FocusTimerState(totalSeconds: 0, remainingSeconds: -5, elapsedSeconds: -3)
        XCTAssertEqual(zeroTotal.totalSeconds, 1)
        XCTAssertEqual(zeroTotal.remainingSeconds, 0)
        XCTAssertEqual(zeroTotal.elapsedSeconds, 0)
        XCTAssertEqual(zeroTotal.plannedMinutes, 1)
        XCTAssertEqual(zeroTotal.progress, 1.0, accuracy: 0.0001)

        let overRemaining = FocusTimerState(totalSeconds: 89, remainingSeconds: 500)
        XCTAssertEqual(overRemaining.remainingSeconds, 89)
        XCTAssertEqual(overRemaining.plannedMinutes, 1)

        let ninetySeconds = FocusTimerState(totalSeconds: 90)
        XCTAssertEqual(ninetySeconds.plannedMinutes, 2)

        let completedPartial = FocusTimerState(totalSeconds: 100, remainingSeconds: 50, phase: .completed)
        XCTAssertEqual(completedPartial.progress, 1.0, accuracy: 0.0001)

        XCTAssertEqual(FocusTimerEngine.clampedSeconds(forMinutes: -5), 60)
        XCTAssertEqual(FocusTimerEngine.clampedSeconds(forMinutes: 0), 60)
        XCTAssertEqual(FocusTimerEngine.clampedSeconds(forMinutes: 1), 60)
        XCTAssertEqual(FocusTimerEngine.clampedSeconds(forMinutes: 25), 1_500)
        XCTAssertEqual(FocusTimerEngine.clampedSeconds(forMinutes: 180), 10_800)
        XCTAssertEqual(FocusTimerEngine.clampedSeconds(forMinutes: 500), 10_800)
    }

    func testEngineStartPauseAndResetTransitions() {
        let initial = FocusTimerState(
            taskTitle: "Laundry", taskEmoji: "🧺", badgeColor: .cream,
            totalSeconds: 1_500, soundscape: .lofiBeats
        )
        XCTAssertEqual(initial.phase, .idle)
        XCTAssertEqual(initial.remainingSeconds, 1_500)
        XCTAssertEqual(initial.elapsedSeconds, 0)
        XCTAssertEqual(initial.progress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(initial.plannedMinutes, 25)
        XCTAssertEqual(initial.formattedCountdown, "25:00")

        XCTAssertEqual(FocusTimerEngine.pause(initial), initial)

        let zeroIdle = FocusTimerState(totalSeconds: 60, remainingSeconds: 0, phase: .idle)
        XCTAssertEqual(FocusTimerEngine.start(zeroIdle), zeroIdle)
        let zeroPaused = FocusTimerState(totalSeconds: 60, remainingSeconds: 0, phase: .paused)
        XCTAssertEqual(FocusTimerEngine.start(zeroPaused), zeroPaused)

        let oneSecondIdle = FocusTimerState(totalSeconds: 60, remainingSeconds: 1, phase: .idle)
        XCTAssertEqual(FocusTimerEngine.start(oneSecondIdle).phase, .running)

        let running = FocusTimerEngine.start(initial)
        XCTAssertEqual(running.phase, .running)
        XCTAssertEqual(FocusTimerEngine.start(running), running)

        let ticked = FocusTimerEngine.tick(running, seconds: 300)
        XCTAssertEqual(ticked.remainingSeconds, 1_200)
        XCTAssertEqual(ticked.elapsedSeconds, 300)
        XCTAssertEqual(ticked.progress, 0.2, accuracy: 0.0001)

        let paused = FocusTimerEngine.pause(ticked)
        XCTAssertEqual(paused.phase, .paused)
        XCTAssertEqual(FocusTimerEngine.pause(paused), paused)

        let resumed = FocusTimerEngine.start(paused)
        XCTAssertEqual(resumed.phase, .running)
        XCTAssertEqual(resumed.remainingSeconds, 1_200)

        let resetState = FocusTimerEngine.reset(resumed)
        XCTAssertEqual(resetState.phase, .idle)
        XCTAssertEqual(resetState.remainingSeconds, 1_500)
        XCTAssertEqual(resetState.elapsedSeconds, 0)
        XCTAssertEqual(resetState.progress, 0.0, accuracy: 0.0001)
        XCTAssertEqual(resetState.soundscape, .lofiBeats)
    }

    func testEngineTickNormalZeroOvershootAndNonRunning() {
        let idle = FocusTimerState(taskTitle: "Short", totalSeconds: 10, remainingSeconds: 10, phase: .idle)
        XCTAssertEqual(FocusTimerEngine.tick(idle, seconds: 1), idle)

        let paused = FocusTimerState(
            taskTitle: "Short", totalSeconds: 10, remainingSeconds: 5, elapsedSeconds: 5, phase: .paused
        )
        XCTAssertEqual(FocusTimerEngine.tick(paused, seconds: 2), paused)

        let running = FocusTimerEngine.start(idle)
        XCTAssertEqual(FocusTimerEngine.tick(running, seconds: 0), running)
        XCTAssertEqual(FocusTimerEngine.tick(running, seconds: -3), running)

        let afterThree = FocusTimerEngine.tick(running, seconds: 3)
        XCTAssertEqual(afterThree.phase, .running)
        XCTAssertEqual(afterThree.remainingSeconds, 7)
        XCTAssertEqual(afterThree.elapsedSeconds, 3)

        let twoLeft = FocusTimerState(totalSeconds: 10, remainingSeconds: 2, elapsedSeconds: 8, phase: .running)
        let oneLeft = FocusTimerEngine.tick(twoLeft)
        XCTAssertEqual(oneLeft.phase, .running)
        XCTAssertEqual(oneLeft.remainingSeconds, 1)
        XCTAssertEqual(oneLeft.elapsedSeconds, 9)

        let exactZero = FocusTimerEngine.tick(afterThree, seconds: 7)
        XCTAssertEqual(exactZero.phase, .completed)
        XCTAssertEqual(exactZero.remainingSeconds, 0)
        XCTAssertEqual(exactZero.elapsedSeconds, 10)
        XCTAssertEqual(exactZero.progress, 1.0, accuracy: 0.0001)

        XCTAssertEqual(FocusTimerEngine.tick(exactZero, seconds: 5), exactZero)
        XCTAssertEqual(FocusTimerEngine.start(exactZero), exactZero)
        XCTAssertEqual(FocusTimerEngine.pause(exactZero), exactZero)

        let zeroRunning = FocusTimerState(totalSeconds: 10, remainingSeconds: 0, elapsedSeconds: 7, phase: .running)
        let finalized = FocusTimerEngine.tick(zeroRunning, seconds: 1)
        XCTAssertEqual(finalized.phase, .completed)
        XCTAssertEqual(finalized.remainingSeconds, 0)
        XCTAssertEqual(finalized.elapsedSeconds, 7)

        let nearEnd = FocusTimerState(
            taskTitle: "Overshoot", totalSeconds: 10, remainingSeconds: 2, elapsedSeconds: 8, phase: .running
        )
        let overshot = FocusTimerEngine.tick(nearEnd, seconds: 10)
        XCTAssertEqual(overshot.phase, .completed)
        XCTAssertEqual(overshot.remainingSeconds, 0)
        XCTAssertEqual(overshot.elapsedSeconds, 10)
    }

    func testEngineAdjustMinutesPlusMinusAndClamps() {
        XCTAssertEqual(FocusTimerEngine.minTotalSeconds, 60)
        XCTAssertEqual(FocusTimerEngine.maxTotalSeconds, 10_800)
        XCTAssertEqual(FocusTimerEngine.quickPresetMinutes, [15, 25, 45])

        let base = FocusTimerState(
            taskTitle: "Laundry", totalSeconds: 1_500, remainingSeconds: 900, elapsedSeconds: 600, phase: .running
        )
        XCTAssertEqual(FocusTimerEngine.adjustMinutes(base, deltaMinutes: 0), base)

        let extended = FocusTimerEngine.adjustMinutes(base, deltaMinutes: 5)
        XCTAssertEqual(extended.remainingSeconds, 1_200)
        XCTAssertEqual(extended.totalSeconds, 1_800)
        XCTAssertEqual(extended.elapsedSeconds, 600)

        let shortened = FocusTimerEngine.adjustMinutes(extended, deltaMinutes: -5)
        XCTAssertEqual(shortened.remainingSeconds, 900)
        XCTAssertEqual(shortened.totalSeconds, 1_500)

        let pausedAdjusted = FocusTimerEngine.adjustMinutes(
            FocusTimerState(totalSeconds: 600, remainingSeconds: 360, elapsedSeconds: 240, phase: .paused),
            deltaMinutes: -5
        )
        XCTAssertEqual(pausedAdjusted.remainingSeconds, 60)
        XCTAssertEqual(pausedAdjusted.totalSeconds, 300)

        let minRemainingWithElapsed = FocusTimerState(
            totalSeconds: 600, remainingSeconds: 60, elapsedSeconds: 540, phase: .running
        )
        let unchangedAtFloor = FocusTimerEngine.adjustMinutes(minRemainingWithElapsed, deltaMinutes: -5)
        XCTAssertEqual(unchangedAtFloor.remainingSeconds, 60)
        XCTAssertEqual(unchangedAtFloor.totalSeconds, 600)

        let subMinuteRemaining = FocusTimerState(
            totalSeconds: 600, remainingSeconds: 45, elapsedSeconds: 555, phase: .running
        )
        let unchangedSubMinute = FocusTimerEngine.adjustMinutes(subMinuteRemaining, deltaMinutes: -5)
        XCTAssertEqual(unchangedSubMinute, subMinuteRemaining)

        let low = FocusTimerState(taskTitle: "Short", totalSeconds: 180, remainingSeconds: 180, phase: .idle)
        let minClamped = FocusTimerEngine.adjustMinutes(low, deltaMinutes: -5)
        XCTAssertEqual(minClamped.remainingSeconds, 60)
        XCTAssertEqual(minClamped.totalSeconds, 60)
        XCTAssertEqual(FocusTimerEngine.adjustMinutes(minClamped, deltaMinutes: -5), minClamped)

        let high = FocusTimerState(taskTitle: "Marathon", totalSeconds: 10_680, remainingSeconds: 10_680, phase: .idle)
        let maxClamped = FocusTimerEngine.adjustMinutes(high, deltaMinutes: 5)
        XCTAssertEqual(maxClamped.remainingSeconds, 10_800)
        XCTAssertEqual(maxClamped.totalSeconds, 10_800)
        XCTAssertEqual(FocusTimerEngine.adjustMinutes(maxClamped, deltaMinutes: 5), maxClamped)

        let totalCeiling = FocusTimerState(
            totalSeconds: 10_740, remainingSeconds: 10_200, elapsedSeconds: 540, phase: .running
        )
        let cappedTotal = FocusTimerEngine.adjustMinutes(totalCeiling, deltaMinutes: 5)
        XCTAssertEqual(cappedTotal.remainingSeconds, 10_500)
        XCTAssertEqual(cappedTotal.totalSeconds, 10_800)

        let completed = FocusTimerEngine.completeEarly(base)
        XCTAssertEqual(completed.phase, .completed)
        XCTAssertEqual(completed.remainingSeconds, 0)
        XCTAssertEqual(completed.elapsedSeconds, 600)
        XCTAssertEqual(completed.progress, 1.0, accuracy: 0.0001)
        XCTAssertEqual(FocusTimerEngine.adjustMinutes(completed, deltaMinutes: 5), completed)
        XCTAssertEqual(FocusTimerEngine.completeEarly(completed), completed)
        let idleComplete = FocusTimerEngine.completeEarly(FocusTimerState(totalSeconds: 300, phase: .idle))
        XCTAssertEqual(idleComplete.elapsedSeconds, 0)
    }

    func testSoundscapeServiceTracksPlaybackAndSilenceSafely() {
        let service = FocusSoundscapeService()
        XCTAssertEqual(service.activeSoundscape, .silence)
        XCTAssertFalse(service.isPlaying)

        service.stop()
        XCTAssertFalse(service.isPlaying)
        XCTAssertEqual(service.activeSoundscape, .silence)

        for kind in SoundscapeKind.allCases where kind != .silence {
            service.start(soundscape: kind)
            XCTAssertEqual(service.activeSoundscape, kind)
            XCTAssertTrue(service.isPlaying)
        }

        service.start(soundscape: .silence)
        XCTAssertEqual(service.activeSoundscape, .silence)
        XCTAssertFalse(service.isPlaying)

        service.start(soundscape: .brownNoise)
        XCTAssertTrue(service.isPlaying)
        service.stop()
        XCTAssertFalse(service.isPlaying)
        XCTAssertEqual(service.activeSoundscape, .brownNoise)
    }

    func testSoundscapeSynthStateProducesBoundedSamplesForAllKinds() {
        for kind in SoundscapeKind.allCases {
            let synth = FocusSoundscapeSynthState(soundscape: kind, sampleRate: 44_100)
            var hasNonZero = false
            for _ in 0..<512 {
                let sample = synth.nextSample()
                XCTAssertTrue(sample.isFinite)
                XCTAssertGreaterThanOrEqual(sample, -0.35)
                XCTAssertLessThanOrEqual(sample, 0.35)
                if abs(sample) > 0.000_01 {
                    hasNonZero = true
                }
            }
            if kind == .silence {
                XCTAssertFalse(hasNonZero)
            } else {
                XCTAssertTrue(hasNonZero, "Expected non-zero audio synthesis for \(kind)")
            }
        }
    }
}
