import Foundation
import Observation
#if canImport(FamilyControls)
import FamilyControls
#endif
#if canImport(ManagedSettings)
import ManagedSettings
#endif

/// Categories used to organize selectable distracting apps inside App Blocking settings.
public enum BlockableAppCategory: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case social
    case video
    case messaging
    case gaming
    case custom

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .social: return "Social"
        case .video: return "Video"
        case .messaging: return "Messaging"
        case .gaming: return "Gaming"
        case .custom: return "Custom"
        }
    }
}

/// Representable app entry that users can select to block until their daily task target is reached.
public struct BlockableAppItem: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let category: BlockableAppCategory
    public let symbolName: String
    public let isCustom: Bool

    public init(
        id: String,
        name: String,
        category: BlockableAppCategory,
        symbolName: String,
        isCustom: Bool = false
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.symbolName = symbolName
        self.isCustom = isCustom
    }
}

/// Persisted App Blocking settings controlling shield activation, selected apps, and daily unlock threshold.
public struct AppBlockingConfiguration: Codable, Equatable, Sendable {
    public static let minRequiredTasks = 1
    public static let maxRequiredTasks = 10
    public static let defaultRequiredTasks = 3

    public var isEnabled: Bool
    public var requiredTasksToUnlock: Int
    public var blockedAppIDs: Set<String>
    public var customApps: [BlockableAppItem]

    public init(
        isEnabled: Bool = false,
        requiredTasksToUnlock: Int = AppBlockingConfiguration.defaultRequiredTasks,
        blockedAppIDs: Set<String> = [],
        customApps: [BlockableAppItem] = []
    ) {
        self.isEnabled = isEnabled
        self.requiredTasksToUnlock = Self.clampedThreshold(requiredTasksToUnlock)
        self.blockedAppIDs = blockedAppIDs
        self.customApps = customApps
    }

    public static func clampedThreshold(_ value: Int) -> Int {
        min(max(value, minRequiredTasks), maxRequiredTasks)
    }

    public func isUnlocked(completedTasksToday: Int) -> Bool {
        guard isEnabled, !blockedAppIDs.isEmpty else { return true }
        return completedTasksToday >= requiredTasksToUnlock
    }

    public func remainingTasksToUnlock(completedTasksToday: Int) -> Int {
        guard isEnabled, !blockedAppIDs.isEmpty else { return 0 }
        return max(0, requiredTasksToUnlock - max(0, completedTasksToday))
    }

    public func unlockProgress(completedTasksToday: Int) -> Double {
        let target = max(1, requiredTasksToUnlock)
        return min(1.0, Double(max(0, completedTasksToday)) / Double(target))
    }

    public var summaryText: String {
        guard isEnabled else { return "Off" }
        let appCount = blockedAppIDs.count
        if appCount == 0 {
            return "Select apps"
        }
        let appWord = appCount == 1 ? "app" : "apps"
        let taskWord = requiredTasksToUnlock == 1 ? "task" : "tasks"
        return "\(appCount) \(appWord) • \(requiredTasksToUnlock) \(taskWord)"
    }
}

/// Curated catalog of common distraction apps and pure helpers for App Blocking rules.
public enum AppBlockingEngine: Sendable {
    public static let storageKey = "neblii.appBlocking.configuration"
    public static let quickTaskPresets: [Int] = [1, 3, 5, 8]

    public static let defaultCatalog: [BlockableAppItem] = [
        BlockableAppItem(id: "app.instagram", name: "Instagram", category: .social, symbolName: "camera.aperture"),
        BlockableAppItem(id: "app.tiktok", name: "TikTok", category: .social, symbolName: "music.note"),
        BlockableAppItem(id: "app.x", name: "X", category: .social, symbolName: "bubble.left.and.text.bubble.right"),
        BlockableAppItem(id: "app.threads", name: "Threads", category: .social, symbolName: "at"),
        BlockableAppItem(id: "app.reddit", name: "Reddit", category: .social, symbolName: "text.bubble"),
        BlockableAppItem(id: "app.snapchat", name: "Snapchat", category: .social, symbolName: "sparkles"),
        BlockableAppItem(id: "app.youtube", name: "YouTube", category: .video, symbolName: "play.rectangle.fill"),
        BlockableAppItem(id: "app.netflix", name: "Netflix", category: .video, symbolName: "film"),
        BlockableAppItem(id: "app.twitch", name: "Twitch", category: .video, symbolName: "tv"),
        BlockableAppItem(id: "app.discord", name: "Discord", category: .messaging, symbolName: "headphones"),
        BlockableAppItem(id: "app.telegram", name: "Telegram", category: .messaging, symbolName: "paperplane.fill"),
        BlockableAppItem(id: "app.games", name: "Games", category: .gaming, symbolName: "gamecontroller.fill")
    ]

    public static func allApps(including customApps: [BlockableAppItem]) -> [BlockableAppItem] {
        defaultCatalog + customApps
    }

    public static func makeCustomApp(named rawName: String) -> BlockableAppItem? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let slug = trimmed.lowercased().filter { $0.isLetter || $0.isNumber }
        let identifier = "custom.\(slug.isEmpty ? UUID().uuidString.lowercased() : slug)"
        return BlockableAppItem(
            id: identifier,
            name: trimmed,
            category: .custom,
            symbolName: "app.badge.fill",
            isCustom: true
        )
    }

    public static func completedTasksToday(from tasks: [NebliiTask], now: Date = Date()) -> Int {
        let calendar = Calendar.current
        return tasks.filter { task in
            guard task.isCompleted else { return false }
            if let completedAt = task.completedAt {
                return calendar.isDate(completedAt, inSameDayAs: now)
            }
            if let scheduledDate = task.scheduledDate {
                return calendar.isDate(scheduledDate, inSameDayAs: now)
            }
            return calendar.isDate(task.createdAt, inSameDayAs: now)
        }.count
    }
}

/// Observable store persisting App Blocking rules and synchronizing optional Screen Time shields.
@MainActor
@Observable
public final class AppBlockingStore {
    public static let shared = AppBlockingStore()

    public var configuration: AppBlockingConfiguration {
        didSet {
            persist()
            syncShieldIfNeeded()
        }
    }

    public private(set) var isCurrentlyShielded = false
    public private(set) var lastCompletedTodayCount = 0
    public private(set) var screenTimeStatusNote: String?

    private let defaults: UserDefaults
    private let storageKey: String

    #if canImport(FamilyControls)
    public var familyActivitySelection = FamilyActivitySelection() {
        didSet { syncShieldIfNeeded() }
    }
    #endif

    public init(
        defaults: UserDefaults = .standard,
        storageKey: String = AppBlockingEngine.storageKey
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.configuration = Self.load(from: defaults, key: storageKey)
    }

    public var allAvailableApps: [BlockableAppItem] {
        AppBlockingEngine.allApps(including: configuration.customApps)
    }

    public func toggleApp(_ appID: String) {
        if configuration.blockedAppIDs.contains(appID) {
            configuration.blockedAppIDs.remove(appID)
        } else {
            configuration.blockedAppIDs.insert(appID)
        }
        NebliiHaptics.selection()
    }

    public func setRequiredTasks(_ count: Int) {
        configuration.requiredTasksToUnlock = AppBlockingConfiguration.clampedThreshold(count)
        NebliiHaptics.selection()
    }

    public func addCustomApp(named rawName: String) -> Bool {
        guard let item = AppBlockingEngine.makeCustomApp(named: rawName) else { return false }
        let duplicate = allAvailableApps.contains {
            $0.name.caseInsensitiveCompare(item.name) == .orderedSame
        }
        if !duplicate {
            configuration.customApps.append(item)
        }
        let targetID = allAvailableApps.first {
            $0.name.caseInsensitiveCompare(item.name) == .orderedSame
        }?.id ?? item.id
        configuration.blockedAppIDs.insert(targetID)
        NebliiHaptics.success()
        return true
    }

    public func syncUnlockStatus(completedTodayCount: Int) {
        lastCompletedTodayCount = max(0, completedTodayCount)
        syncShieldIfNeeded()
    }

    public func requestScreenTimeAuthorization() async {
        #if canImport(FamilyControls)
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            screenTimeStatusNote = "Screen Time connected."
            syncShieldIfNeeded()
        } catch {
            screenTimeStatusNote = "Screen Time requires Apple Family Controls signing; Neblii App Guard stays active locally."
        }
        #else
        screenTimeStatusNote = "Neblii App Guard tracks your blocked list and daily unlock target locally."
        #endif
    }

    private func syncShieldIfNeeded() {
        let shouldLock = !configuration.isUnlocked(completedTasksToday: lastCompletedTodayCount)
        isCurrentlyShielded = shouldLock
        #if canImport(FamilyControls) && canImport(ManagedSettings)
        guard AuthorizationCenter.shared.authorizationStatus == .approved else { return }
        let store = ManagedSettingsStore()
        if shouldLock {
            let tokens = familyActivitySelection.applicationTokens
            store.shield.applications = tokens.isEmpty ? nil : tokens
        } else {
            store.shield.applications = nil
        }
        #endif
    }

    private func persist() {
        guard let encoded = try? JSONEncoder().encode(configuration) else { return }
        defaults.set(encoded, forKey: storageKey)
    }

    private static func load(from defaults: UserDefaults, key: String) -> AppBlockingConfiguration {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(AppBlockingConfiguration.self, from: data) else {
            return AppBlockingConfiguration()
        }
        return decoded
    }
}
