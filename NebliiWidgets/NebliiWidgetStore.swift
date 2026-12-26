#if canImport(AppIntents)
import AppIntents
#endif
import Foundation
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if canImport(WidgetKit)
import WidgetKit
#endif

/// App Group constants matching `NebliiPersistence` in the main app target.
enum NebliiWidgetAppGroup {
    static let identifier = "group.com.neblii.shared"
    static let snapshotKey = "neblii.widget.tasks.snapshot"
    static let focusStateKey = "neblii.widget.focus.snapshot"
    static let pendingTaskCompletionsKey = "neblii.widget.tasks.pendingCompletions"
}

/// Self-contained task projection matching `WidgetTaskSnapshot` JSON schema.
struct NebliiWidgetTaskItem: Codable, Hashable, Sendable, Identifiable {
    let id: UUID
    let title: String
    let emoji: String
    let badgeColorHex: String
    let section: String
    let startTime: Date?
    let durationMinutes: Int
    var isCompleted: Bool
}

/// Self-contained focus projection matching `FocusActivitySnapshot` JSON schema.
struct NebliiWidgetFocusItem: Codable, Hashable, Sendable {
    let taskID: UUID?
    let taskTitle: String
    let taskEmoji: String
    let totalSeconds: Int
    let remainingSeconds: Int
    let isRunning: Bool
    let soundscape: String
    let updatedAt: Date

    var soundscapeDisplayName: String {
        switch soundscape {
        case "silence":
            return "Silence"
        case "lofiBeats":
            return "Lo-Fi Beats"
        case "rainOnWindow":
            return "Rain on Window"
        case "brownNoise":
            return "Brown Noise"
        case "forestBreeze":
            return "Forest Breeze"
        case "softPiano":
            return "Soft Piano"
        default:
            return "Focus Audio"
        }
    }
}

/// App Group defaults reader/writer used inside the `NebliiWidgets` extension.
struct NebliiWidgetStore: Sendable {
    let suiteName: String?
    private let appGroupContainerURLProvider: @Sendable (String) -> URL?

    init(
        suiteName: String? = NebliiWidgetAppGroup.identifier,
        appGroupContainerURLProvider: @escaping @Sendable (String) -> URL? = {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
        }
    ) {
        self.suiteName = suiteName
        self.appGroupContainerURLProvider = appGroupContainerURLProvider
    }

    /// `true` only when the shared App Group container is actually provisioned for this build.
    var isSharedContainerAvailable: Bool {
        guard let suiteName, !suiteName.isEmpty else {
            return false
        }
        return appGroupContainerURLProvider(suiteName) != nil
    }

    private func resolveDefaults() -> UserDefaults {
        guard let suiteName, !suiteName.isEmpty else {
            return .standard
        }
        if suiteName == NebliiWidgetAppGroup.identifier,
           appGroupContainerURLProvider(suiteName) == nil {
            return .standard
        }
        return UserDefaults(suiteName: suiteName) ?? .standard
    }

    func loadTasks() -> [NebliiWidgetTaskItem] {
        guard let data = resolveDefaults().data(forKey: NebliiWidgetAppGroup.snapshotKey) else {
            return []
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([NebliiWidgetTaskItem].self, from: data)) ?? []
    }

    func saveTasks(_ tasks: [NebliiWidgetTaskItem]) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(tasks) else {
            return
        }
        resolveDefaults().set(data, forKey: NebliiWidgetAppGroup.snapshotKey)
    }

    func loadFocus() -> NebliiWidgetFocusItem? {
        guard let data = resolveDefaults().data(forKey: NebliiWidgetAppGroup.focusStateKey) else {
            return nil
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(NebliiWidgetFocusItem.self, from: data)
    }

    func toggleTask(idString: String) {
        guard let targetID = UUID(uuidString: idString) else {
            return
        }
        var tasks = loadTasks()
        guard let index = tasks.firstIndex(where: { $0.id == targetID }) else {
            return
        }
        tasks[index].isCompleted.toggle()
        saveTasks(tasks)
        recordPendingTaskCompletion(taskID: targetID, isCompleted: tasks[index].isCompleted)
    }

    private func recordPendingTaskCompletion(taskID: UUID, isCompleted: Bool) {
        let defaults = resolveDefaults()
        var pending: [String: Bool]
        if let data = defaults.data(forKey: NebliiWidgetAppGroup.pendingTaskCompletionsKey),
           let decoded = try? JSONDecoder().decode([String: Bool].self, from: data) {
            pending = decoded
        } else {
            pending = [:]
        }
        pending[taskID.uuidString] = isCompleted
        if let encoded = try? JSONEncoder().encode(pending) {
            defaults.set(encoded, forKey: NebliiWidgetAppGroup.pendingTaskCompletionsKey)
        }
    }

    static var sampleTasks: [NebliiWidgetTaskItem] {
        [
            NebliiWidgetTaskItem(
                id: UUID(),
                title: "Morning routine",
                emoji: "☀️",
                badgeColorHex: "#FFE6D4",
                section: "morning",
                startTime: nil,
                durationMinutes: 30,
                isCompleted: true
            ),
            NebliiWidgetTaskItem(
                id: UUID(),
                title: "Deep work",
                emoji: "🧠",
                badgeColorHex: "#FFF8E7",
                section: "morning",
                startTime: nil,
                durationMinutes: 90,
                isCompleted: false
            ),
            NebliiWidgetTaskItem(
                id: UUID(),
                title: "Lunch break",
                emoji: "🥗",
                badgeColorHex: "#DCEFE0",
                section: "day",
                startTime: nil,
                durationMinutes: 45,
                isCompleted: false
            )
        ]
    }
}

/// Self-contained Cosmic Latte + OLED black color helpers for widgets.
enum NebliiWidgetPalette {
    static let cosmicLatte = Color(.sRGB, red: 1.0, green: 0.973, blue: 0.906, opacity: 1.0)
    static let cosmicLatteSoft = Color(.sRGB, red: 0.918, green: 0.902, blue: 0.867, opacity: 1.0)
    static let canvasDark = Color(.sRGB, red: 0.0, green: 0.0, blue: 0.0, opacity: 1.0)
    static let success = Color(.sRGB, red: 0.278, green: 0.788, blue: 0.514, opacity: 1.0)

    static var accent: Color {
        adaptive(lightHex: "#111111", darkHex: "#FFF8E7")
    }

    static var surfacePill: Color {
        adaptive(lightHex: "#F2F0EA", darkHex: "#1F1F1F")
    }

    static var systemBackground: Color {
        adaptive(lightHex: "#FFFFFF", darkHex: "#000000")
    }

    static var primaryInk: Color {
        adaptive(lightHex: "#111111", darkHex: "#F5F2EB")
    }

    static var secondaryInk: Color {
        adaptive(lightHex: "#5C5A55", darkHex: "#A8A39A")
    }

    static func adaptive(lightHex: String, darkHex: String) -> Color {
        #if canImport(UIKit)
        Color(
            uiColor: UIColor { traits in
                let hex = traits.userInterfaceStyle == .dark ? darkHex : lightHex
                return UIColor(color(hex: hex))
            }
        )
        #else
        color(hex: darkHex)
        #endif
    }

    static func color(hex: String) -> Color {
        let cleaned = hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, cleaned.allSatisfy(\.isHexDigit) else {
            return cosmicLatteSoft
        }
        var value: UInt64 = 0
        guard Scanner(string: cleaned).scanHexInt64(&value) else {
            return cosmicLatteSoft
        }
        let red = Double((value >> 16) & 0xFF) / 255.0
        let green = Double((value >> 8) & 0xFF) / 255.0
        let blue = Double(value & 0xFF) / 255.0
        return Color(.sRGB, red: red, green: green, blue: blue, opacity: 1.0)
    }
}

#if canImport(AppIntents)
/// Interactive widget button intent toggling a task's completion inside App Group defaults.
struct ToggleWidgetTaskIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Task Completion"
    static let openAppWhenRun: Bool = false

    @Parameter(title: "Task ID")
    var taskIDString: String

    init() {
        self.taskIDString = ""
    }

    init(taskIDString: String) {
        self.taskIDString = taskIDString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        NebliiWidgetStore().toggleTask(idString: taskIDString)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        return .result()
    }
}
#endif
