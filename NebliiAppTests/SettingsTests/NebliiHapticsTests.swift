import Foundation
import SwiftData
import XCTest

@testable import NebliiApp

private final class SpyNebliiHapticDriver: NebliiHapticDriver, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [NebliiHapticEvent] = []

    var events: [NebliiHapticEvent] {
        lock.withLock { recorded }
    }

    @MainActor
    func trigger(_ event: NebliiHapticEvent) {
        lock.withLock {
            recorded.append(event)
        }
    }
}

final class NebliiHapticsTests: XCTestCase {
    @MainActor
    override func tearDown() {
        NebliiHaptics.resetDriver()
        NebliiHaptics.setEnabled(true)
        super.tearDown()
    }

    @MainActor
    func testHapticsHonorsEnabledStateAndSettingsToggle() throws {
        let spy = SpyNebliiHapticDriver()
        NebliiHaptics.setDriver(spy)

        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Iram", hapticsEnabled: true)
        context.insert(profile)
        try context.save()

        NebliiHaptics.sync(with: profile)
        NebliiHaptics.selection()
        NebliiHaptics.lightImpact()
        NebliiHaptics.mediumImpact()
        NebliiHaptics.success()
        NebliiHaptics.warning()
        NebliiHaptics.error()
        XCTAssertEqual(
            spy.events,
            [.selection, .lightImpact, .mediumImpact, .success, .warning, .error]
        )

        let viewModel = SettingsViewModel()
        viewModel.updateHapticsEnabled(false, profile: profile, in: context)
        XCTAssertFalse(NebliiHaptics.isEnabled)

        let countAfterDisable = spy.events.count
        NebliiHaptics.selection()
        NebliiHaptics.success()
        NebliiHaptics.warning()
        XCTAssertEqual(spy.events.count, countAfterDisable)

        viewModel.updateHapticsEnabled(true, profile: profile, in: context)
        XCTAssertTrue(NebliiHaptics.isEnabled)
        XCTAssertEqual(spy.events.count, countAfterDisable + 1)
        XCTAssertEqual(spy.events.last, .success)
    }
}
