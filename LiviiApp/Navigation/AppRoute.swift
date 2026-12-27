import Foundation

/// Navigation stack destinations pushed from any tab.
public enum AppRoute: Hashable, Sendable {
    case taskDetail(UUID)
    case routineDetail(UUID)
    case calendarSettings
    case appSettings
    case legalPrivacy
    case legalDocument(LegalDocumentKind)
    case routinesLibrary
}

/// Modal sheets presented over the active tab shell.
public enum AppSheet: Identifiable, Hashable, Sendable {
    case taskComposer(editingTaskID: UUID?)
    case aiCompanion
    case moodCheckIn

    public var id: String {
        switch self {
        case .taskComposer(let editingTaskID):
            return "taskComposer-\(editingTaskID?.uuidString ?? "new")"
        case .aiCompanion:
            return "aiCompanion"
        case .moodCheckIn:
            return "moodCheckIn"
        }
    }
}

/// Supported `livii://` universal and custom scheme deep links.
public enum LiviiDeepLink: Equatable, Sendable {
    case tab(AppTab)
    case aiCompanion
    case task(UUID)
    case route(AppRoute)

    /// Parses a `livii://` URL into a strongly-typed `LiviiDeepLink`.
    public static func parse(_ url: URL) -> LiviiDeepLink? {
        guard url.scheme?.lowercased() == "livii" else {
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
