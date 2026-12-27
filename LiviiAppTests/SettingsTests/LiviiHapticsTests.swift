import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

private final class SpyLiviiHapticDriver: LiviiHapticDriver, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [LiviiHapticEvent] = []

    var events: [LiviiHapticEvent] {
        lock.withLock { recorded }
    }

    @MainActor
    func trigger(_ event: LiviiHapticEvent) {
        lock.withLock {
            recorded.append(event)
        }
    }
}

final class LiviiHapticsTests: XCTestCase {
    @MainActor
    func testHapticsHonorsEnabledStateAndSettingsToggle() throws {
        defer {
            LiviiHaptics.resetDriver()
            LiviiHaptics.setEnabled(true)
        }
        let spy = SpyLiviiHapticDriver()
        LiviiHaptics.setDriver(spy)

        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Iram", hapticsEnabled: true)
        context.insert(profile)
        try context.save()

        LiviiHaptics.sync(with: profile)
        LiviiHaptics.selection()
        LiviiHaptics.lightImpact()
        LiviiHaptics.mediumImpact()
        LiviiHaptics.success()
        LiviiHaptics.warning()
        LiviiHaptics.error()
        XCTAssertEqual(
            spy.events,
            [.selection, .lightImpact, .mediumImpact, .success, .warning, .error]
        )

        let viewModel = SettingsViewModel()
        viewModel.updateHapticsEnabled(false, profile: profile, in: context)
        XCTAssertFalse(LiviiHaptics.isEnabled)

        let countAfterDisable = spy.events.count
        LiviiHaptics.selection()
        LiviiHaptics.success()
        LiviiHaptics.warning()
        XCTAssertEqual(spy.events.count, countAfterDisable)

        viewModel.updateHapticsEnabled(true, profile: profile, in: context)
        XCTAssertTrue(LiviiHaptics.isEnabled)
        XCTAssertEqual(spy.events.count, countAfterDisable + 1)
        XCTAssertEqual(spy.events.last, .success)
    }
}
