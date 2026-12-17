#if canImport(ActivityKit)
import ActivityKit
#endif
import Foundation
import Observation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Abstraction over ActivityKit Live Activity lifecycle for deterministic testing.
public protocol OrbitoaLiveActivityControlling: Sendable {
    var areActivitiesEnabled: Bool { get }
    var activeActivityCount: Int { get }
    func startActivity(
        attributes: OrbitoaFocusActivityAttributes,
        state: OrbitoaFocusActivityAttributes.ContentState
    ) throws -> String?
    func updateActiveActivities(state: OrbitoaFocusActivityAttributes.ContentState) async
    func endActiveActivities(finalState: OrbitoaFocusActivityAttributes.ContentState?) async
}

/// Abstraction over WidgetKit timeline reloads for deterministic testing.
public protocol OrbitoaWidgetReloading: Sendable {
    func reloadAllTimelines()
    func reloadTimelines(ofKind kind: String)
}

/// Production ActivityKit controller for `OrbitoaFocusActivityAttributes`.
public struct LiveOrbitoaActivityController: OrbitoaLiveActivityControlling {
    public init() {}

    public var areActivitiesEnabled: Bool {
        #if canImport(ActivityKit)
        ActivityAuthorizationInfo().areActivitiesEnabled
        #else
        false
        #endif
    }

    public var activeActivityCount: Int {
        #if canImport(ActivityKit)
        Activity<OrbitoaFocusActivityAttributes>.activities.count
        #else
        0
        #endif
    }

    public func startActivity(
        attributes: OrbitoaFocusActivityAttributes,
        state: OrbitoaFocusActivityAttributes.ContentState
    ) throws -> String? {
        #if canImport(ActivityKit)
        let content = ActivityContent(state: state, staleDate: nil)
        let activity = try Activity.request(
            attributes: attributes,
            content: content,
            pushType: nil
        )
        return activity.id
        #else
        return nil
        #endif
    }

    public func updateActiveActivities(state: OrbitoaFocusActivityAttributes.ContentState) async {
        #if canImport(ActivityKit)
        let content = ActivityContent(state: state, staleDate: nil)
        for activity in Activity<OrbitoaFocusActivityAttributes>.activities {
            await activity.update(content)
        }
        #endif
    }

    public func endActiveActivities(finalState: OrbitoaFocusActivityAttributes.ContentState?) async {
        #if canImport(ActivityKit)
        let content = finalState.map { ActivityContent(state: $0, staleDate: nil) }
        for activity in Activity<OrbitoaFocusActivityAttributes>.activities {
            await activity.end(content, dismissalPolicy: .immediate)
        }
        #endif
    }
}

/// Production WidgetKit reloader backed by `WidgetCenter.shared`.
public struct LiveOrbitoaWidgetReloader: OrbitoaWidgetReloading {
    public init() {}

    public func reloadAllTimelines() {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }

    public func reloadTimelines(ofKind kind: String) {
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: kind)
        #endif
    }
}

/// Coordinates App Group snapshots, WidgetKit timeline refreshes, and Focus Live Activities.
@Observable
@MainActor
public final class OrbitoaLiveActivityManager {
    private let sharedDefaults: OrbitoaSharedDefaults
    private let activityController: any OrbitoaLiveActivityControlling
    private let widgetReloader: any OrbitoaWidgetReloading

    public private(set) var activeActivityID: String?
    public private(set) var lastSyncedState: OrbitoaFocusActivityAttributes.ContentState?
    public private(set) var lastErrorMessage: String?
    public private(set) var reloadCount = 0
    public private(set) var lastReloadDate: Date?

    public init(
        sharedDefaults: OrbitoaSharedDefaults = OrbitoaSharedDefaults(),
        activityController: any OrbitoaLiveActivityControlling = LiveOrbitoaActivityController(),
        widgetReloader: any OrbitoaWidgetReloading = LiveOrbitoaWidgetReloader()
    ) {
        self.sharedDefaults = sharedDefaults
        self.activityController = activityController
        self.widgetReloader = widgetReloader
    }

    /// Maps a persisted `FocusActivitySnapshot` to static ActivityKit attributes.
    public static func makeAttributes(
        from snapshot: FocusActivitySnapshot,
        badgeColorHex: String = OrbitoaBadgeColor.lavender.hexValue
    ) -> OrbitoaFocusActivityAttributes {
        OrbitoaFocusActivityAttributes(
            taskID: snapshot.taskID,
            taskTitle: snapshot.taskTitle,
            taskEmoji: snapshot.taskEmoji,
            badgeColorHex: badgeColorHex
        )
    }

    /// Maps a `FocusActivitySnapshot` to normalized ActivityKit `ContentState`.
    public static func makeContentState(
        from snapshot: FocusActivitySnapshot,
        referenceDate: Date = Date()
    ) -> OrbitoaFocusActivityAttributes.ContentState {
        OrbitoaFocusActivityAttributes.ContentState.from(
            remainingSeconds: snapshot.remainingSeconds,
            totalSeconds: snapshot.totalSeconds,
            isRunning: snapshot.isRunning,
            soundscapeName: snapshot.soundscape.displayName,
            referenceDate: referenceDate
        )
    }

    /// Synchronizes ActivityKit state with a focus snapshot, handling Simulator entitlement errors safely.
    public func syncFocusSnapshot(
        _ snapshot: FocusActivitySnapshot?,
        badgeColorHex: String = OrbitoaBadgeColor.lavender.hexValue,
        referenceDate: Date = Date()
    ) async {
        guard let snapshot else {
            await endAllActivities()
            return
        }

        let contentState = Self.makeContentState(from: snapshot, referenceDate: referenceDate)
        if !snapshot.isRunning && snapshot.remainingSeconds == 0 {
            await activityController.endActiveActivities(finalState: contentState)
            activeActivityID = nil
            lastSyncedState = contentState
            lastErrorMessage = nil
            return
        }

        let hasExisting = activityController.activeActivityCount > 0 || activeActivityID != nil
        if hasExisting {
            await activityController.updateActiveActivities(state: contentState)
            lastSyncedState = contentState
            lastErrorMessage = nil
            return
        }

        guard activityController.areActivitiesEnabled else {
            lastErrorMessage = "Live Activities are disabled on this device."
            return
        }

        let attributes = Self.makeAttributes(from: snapshot, badgeColorHex: badgeColorHex)
        do {
            activeActivityID = try activityController.startActivity(
                attributes: attributes,
                state: contentState
            )
            lastSyncedState = contentState
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    /// Saves a focus snapshot to App Group defaults, reloads widgets, and updates the Live Activity.
    public func publishFocusSnapshot(
        _ snapshot: FocusActivitySnapshot?,
        badgeColorHex: String = OrbitoaBadgeColor.lavender.hexValue,
        referenceDate: Date = Date()
    ) async {
        sharedDefaults.saveFocusSnapshot(snapshot)
        reloadWidgets(at: referenceDate)
        await syncFocusSnapshot(snapshot, badgeColorHex: badgeColorHex, referenceDate: referenceDate)
    }

    /// Saves task snapshots to App Group defaults and refreshes Home/Lock Screen widgets.
    public func publishWidgetTasks(_ tasks: [WidgetTaskSnapshot], at date: Date = Date()) {
        sharedDefaults.saveWidgetTasks(tasks)
        reloadWidgets(at: date)
    }

    /// Reads the latest focus snapshot from App Group defaults and refreshes Live Activity and widgets.
    public func syncFromSharedDefaults(referenceDate: Date = Date()) async {
        let snapshot = sharedDefaults.loadFocusSnapshot()
        reloadWidgets(at: referenceDate)
        await syncFocusSnapshot(snapshot, referenceDate: referenceDate)
    }

    /// Triggers WidgetKit to reload all Orbitoa timelines.
    public func reloadWidgets(at date: Date = Date()) {
        widgetReloader.reloadAllTimelines()
        reloadCount += 1
        lastReloadDate = date
    }

    /// Ends all active focus Live Activities immediately.
    public func endAllActivities() async {
        await activityController.endActiveActivities(finalState: nil)
        activeActivityID = nil
        lastSyncedState = nil
        lastErrorMessage = nil
    }
}
