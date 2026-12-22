import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private final class SpyOrbitoaHapticDriver: OrbitoaHapticDriver, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [OrbitoaHapticEvent] = []

    var events: [OrbitoaHapticEvent] {
        lock.withLock { recorded }
    }

    @MainActor
    func trigger(_ event: OrbitoaHapticEvent) {
        lock.withLock {
            recorded.append(event)
        }
    }
}

final class OrbitoaHapticsTests: XCTestCase {
    @MainActor
    override func tearDown() {
        OrbitoaHaptics.resetDriver()
        OrbitoaHaptics.setEnabled(true)
        super.tearDown()
    }

    @MainActor
    func testHapticsHonorsEnabledStateAndSettingsToggle() throws {
        let spy = SpyOrbitoaHapticDriver()
        OrbitoaHaptics.setDriver(spy)

        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "Iram", hapticsEnabled: true)
        context.insert(profile)
        try context.save()

        OrbitoaHaptics.sync(with: profile)
        OrbitoaHaptics.selection()
        OrbitoaHaptics.lightImpact()
        OrbitoaHaptics.mediumImpact()
        OrbitoaHaptics.success()
        OrbitoaHaptics.warning()
        OrbitoaHaptics.error()
        XCTAssertEqual(
            spy.events,
            [.selection, .lightImpact, .mediumImpact, .success, .warning, .error]
        )

        let viewModel = SettingsViewModel()
        viewModel.updateHapticsEnabled(false, profile: profile, in: context)
        XCTAssertFalse(OrbitoaHaptics.isEnabled)

        let countAfterDisable = spy.events.count
        OrbitoaHaptics.selection()
        OrbitoaHaptics.success()
        OrbitoaHaptics.warning()
        XCTAssertEqual(spy.events.count, countAfterDisable)

        viewModel.updateHapticsEnabled(true, profile: profile, in: context)
        XCTAssertTrue(OrbitoaHaptics.isEnabled)
        XCTAssertEqual(spy.events.count, countAfterDisable + 1)
        XCTAssertEqual(spy.events.last, .success)
    }
}
