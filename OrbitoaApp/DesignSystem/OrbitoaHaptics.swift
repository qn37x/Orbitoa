import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Semantic haptic feedback categories emitted across Orbitoa.
public enum OrbitoaHapticEvent: String, Equatable, Sendable {
    case selection
    case lightImpact
    case mediumImpact
    case success
    case warning
    case error
}

/// Injectable haptic hardware boundary for production UIKit generators and deterministic tests.
public protocol OrbitoaHapticDriver: Sendable {
    @MainActor
    func trigger(_ event: OrbitoaHapticEvent)
}

/// Native iOS haptic driver backed by prepared UIKit feedback generators on the main actor.
public struct LiveOrbitoaHapticDriver: OrbitoaHapticDriver {
    public init() {}

    @MainActor
    public func trigger(_ event: OrbitoaHapticEvent) {
        #if canImport(UIKit)
        switch event {
        case .selection:
            let generator = UISelectionFeedbackGenerator()
            generator.prepare()
            generator.selectionChanged()
        case .lightImpact:
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.prepare()
            generator.impactOccurred()
        case .mediumImpact:
            let generator = UIImpactFeedbackGenerator(style: .medium)
            generator.prepare()
            generator.impactOccurred()
        case .success:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.success)
        case .warning:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.warning)
        case .error:
            let generator = UINotificationFeedbackGenerator()
            generator.prepare()
            generator.notificationOccurred(.error)
        }
        #endif
    }
}

/// Centralized, Sendable haptic coordinator honoring `UserProfile.hapticsEnabled`.
public enum OrbitoaHaptics: Sendable {
    @MainActor private static var enabledState: Bool = true
    @MainActor private static var activeDriver: any OrbitoaHapticDriver = LiveOrbitoaHapticDriver()

    /// Whether haptic feedback is currently enabled for the active local profile.
    @MainActor
    public static var isEnabled: Bool {
        enabledState
    }

    /// Updates the global haptics toggle state.
    @MainActor
    public static func setEnabled(_ enabled: Bool) {
        enabledState = enabled
    }

    /// Synchronizes haptics state with the active `UserProfile` (defaults to `true`).
    @MainActor
    public static func sync(with profile: UserProfile?) {
        enabledState = profile?.hapticsEnabled ?? true
    }

    /// Replaces the underlying driver for unit testing.
    @MainActor
    public static func setDriver(_ driver: any OrbitoaHapticDriver) {
        activeDriver = driver
    }

    /// Restores the default `LiveOrbitoaHapticDriver`.
    @MainActor
    public static func resetDriver() {
        activeDriver = LiveOrbitoaHapticDriver()
    }

    /// Emits `event` only when haptics are enabled.
    @MainActor
    public static func trigger(_ event: OrbitoaHapticEvent) {
        guard enabledState else {
            return
        }
        activeDriver.trigger(event)
    }

    @MainActor public static func selection() { trigger(.selection) }
    @MainActor public static func lightImpact() { trigger(.lightImpact) }
    @MainActor public static func mediumImpact() { trigger(.mediumImpact) }
    @MainActor public static func success() { trigger(.success) }
    @MainActor public static func warning() { trigger(.warning) }
    @MainActor public static func error() { trigger(.error) }
}
