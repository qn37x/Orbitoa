import Foundation

/// Navigation stack destinations pushed from any tab.
public enum AppRoute: Hashable, Sendable {
    case taskDetail(UUID)
    case routineDetail(UUID)
    case lessonDetail(UUID)
    case calendarSettings
    case appSettings
    case paywall
    case desktopCompanion
    case legalPrivacy
    case routinesLibrary
    case accountManagement
}

/// Modal sheets presented over the active tab shell.
public enum AppSheet: Identifiable, Hashable, Sendable {
    case taskComposer(editingTaskID: UUID?)
    case aiCompanion
    case moodCheckIn
    case paywall
    case trophyDetail(UUID)

    public var id: String {
        switch self {
        case .taskComposer(let editingTaskID):
            return "taskComposer-\(editingTaskID?.uuidString ?? "new")"
        case .aiCompanion:
            return "aiCompanion"
        case .moodCheckIn:
            return "moodCheckIn"
        case .paywall:
            return "paywall"
        case .trophyDetail(let trophyID):
            return "trophyDetail-\(trophyID.uuidString)"
        }
    }
}

/// Supported `orbitoa://` universal and custom scheme deep links.
public enum OrbitoaDeepLink: Equatable, Sendable {
    case tab(AppTab)
    case aiCompanion
    case task(UUID)
    case route(AppRoute)

    /// Parses a `orbitoa://` URL into a strongly-typed `OrbitoaDeepLink`.
    public static func parse(_ url: URL) -> OrbitoaDeepLink? {
        guard url.scheme?.lowercased() == "orbitoa" else {
            return nil
        }

        let host = url.host?.lowercased() ?? ""
        switch host {
        case "today":
            return .tab(.today)
        case "todo":
            return .tab(.todo)
        case "focus":
            return .tab(.focus)
        case "progress":
            return .tab(.progress)
        case "ai":
            return .aiCompanion
        case "settings":
            return .route(.appSettings)
        case "paywall":
            return .route(.paywall)
        case "calendars":
            return .route(.calendarSettings)
        case "task":
            guard let idString = url.pathComponents.first(where: { $0 != "/" }),
                  let taskID = UUID(uuidString: idString) else {
                return nil
            }
            return .task(taskID)
        default:
            return nil
        }
    }
}
