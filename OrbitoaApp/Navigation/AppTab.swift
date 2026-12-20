import Foundation

/// Top-level tabs in the Orbitoa native Liquid Glass tab bar.
public enum AppTab: String, CaseIterable, Hashable, Sendable, Identifiable {
    case todo
    case today
    case focus
    case progress

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .todo:
            return "To-do"
        case .today:
            return "Today"
        case .focus:
            return "Focus"
        case .progress:
            return "Progress"
        }
    }

    public var systemImage: String {
        switch self {
        case .todo:
            return "checkmark.square"
        case .today:
            return "calendar"
        case .focus:
            return "circle.dashed"
        case .progress:
            return "chart.bar.fill"
        }
    }

    public var accessibilityLabel: String {
        switch self {
        case .todo:
            return "To-do list"
        case .today:
            return "Today timeline"
        case .focus:
            return "Focus timer"
        case .progress:
            return "Progress and insights"
        }
    }
}
