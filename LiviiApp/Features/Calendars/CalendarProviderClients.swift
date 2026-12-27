#if canImport(CoreGraphics)
import CoreGraphics
#endif
#if canImport(EventKit)
import EventKit
#endif
import Foundation

/// Authorization state for accessing the user's Apple Calendar store.
public enum CalendarAuthorizationStatus: String, CaseIterable, Codable, Sendable, Equatable, Hashable {
    case notDetermined
    case authorized
    case denied
    case restricted

    public var displayName: String {
        switch self {
        case .notDetermined:
            return "Not Connected"
        case .authorized:
            return "Connected"
        case .denied:
            return "Access Denied"
        case .restricted:
            return "Restricted"
        }
    }

    public var isAuthorized: Bool {
        self == .authorized
    }
}

/// Lightweight Sendable descriptor of an external calendar feed.
public struct ExternalCalendarDescriptor: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let provider: CalendarProvider
    public let accountEmail: String
    public let title: String
    public let colorHex: String
    public let isPrimary: Bool

    public init(
        id: String,
        provider: CalendarProvider,
        accountEmail: String,
        title: String,
        colorHex: String = "#8B78FF",
        isPrimary: Bool = false
    ) {
        self.id = id
        self.provider = provider
        self.accountEmail = accountEmail
        self.title = title
        self.colorHex = colorHex
        self.isPrimary = isPrimary
    }
}

/// Lightweight Sendable representation of an event imported from an external calendar.
public struct ExternalCalendarEvent: Identifiable, Equatable, Hashable, Sendable {
    public let eventIdentifier: String
    public let calendarIdentifier: String
    public let provider: CalendarProvider
    public let title: String
    public let notes: String
    public let startDate: Date
    public let endDate: Date
    public let isAllDay: Bool

    public var id: String {
        "\(provider.rawValue):\(eventIdentifier)"
    }

    public init(
        eventIdentifier: String,
        calendarIdentifier: String,
        provider: CalendarProvider,
        title: String,
        notes: String = "",
        startDate: Date,
        endDate: Date,
        isAllDay: Bool = false
    ) {
        self.eventIdentifier = eventIdentifier
        self.calendarIdentifier = calendarIdentifier
        self.provider = provider
        self.title = title
        self.notes = notes
        self.startDate = startDate
        self.endDate = endDate
        self.isAllDay = isAllDay
    }
}

/// Typed errors raised by external calendar provider clients.
public enum CalendarClientError: Error, Equatable, Sendable, LocalizedError {
    case permissionDenied
    case invalidAccountEmail
    case providerUnavailable
    case syncFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Calendar access was denied. Update permissions in Settings to sync events."
        case .invalidAccountEmail:
            return "Please enter a valid email address for this calendar account."
        case .providerUnavailable:
            return "This calendar provider is unavailable on the current platform."
        case .syncFailed(let reason):
            return reason.isEmpty ? "Calendar sync failed. Please try again." : reason
        }
    }
}

/// Abstraction over Apple EventKit calendar discovery and event fetching.
public protocol AppleCalendarClientProtocol: Sendable {
    func authorizationStatus() -> CalendarAuthorizationStatus
    func requestFullAccess() async throws -> Bool
    func fetchCalendars() async throws -> [ExternalCalendarDescriptor]
    func fetchEvents(
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent]
}

/// Thread-safe EventKit implementation of `AppleCalendarClientProtocol`.
public final class LiveAppleCalendarClient: AppleCalendarClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    #if canImport(EventKit)
    private let eventStore = EKEventStore()
    #endif

    public init() {}

    public func authorizationStatus() -> CalendarAuthorizationStatus {
        #if canImport(EventKit)
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined:
            return .notDetermined
        case .fullAccess:
            return .authorized
        case .denied, .writeOnly:
            return .denied
        case .restricted:
            return .restricted
        @unknown default:
            return .denied
        }
        #else
        return .notDetermined
        #endif
    }

    public func requestFullAccess() async throws -> Bool {
        #if canImport(EventKit)
        do {
            return try await eventStore.requestFullAccessToEvents()
        } catch {
            throw CalendarClientError.syncFailed(error.localizedDescription)
        }
        #else
        throw CalendarClientError.providerUnavailable
        #endif
    }

    public func fetchCalendars() async throws -> [ExternalCalendarDescriptor] {
        #if canImport(EventKit)
        guard authorizationStatus() == .authorized else {
            throw CalendarClientError.permissionDenied
        }
        return lock.withLock {
            let defaultID = eventStore.defaultCalendarForNewEvents?.calendarIdentifier
            return eventStore.calendars(for: .event).map { calendar in
                let source: EKSource? = calendar.source
                let accountLabel = source?.title.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let titleText = calendar.title.trimmingCharacters(in: .whitespacesAndNewlines)
                let cgColor: CGColor? = calendar.cgColor
                return ExternalCalendarDescriptor(
                    id: calendar.calendarIdentifier,
                    provider: .appleEventKit,
                    accountEmail: accountLabel.isEmpty ? "iCloud" : accountLabel,
                    title: titleText.isEmpty ? "Calendar" : titleText,
                    colorHex: Self.hexString(from: cgColor),
                    isPrimary: calendar.calendarIdentifier == defaultID
                )
            }
        }
        #else
        throw CalendarClientError.providerUnavailable
        #endif
    }

    public func fetchEvents(
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent] {
        #if canImport(EventKit)
        guard authorizationStatus() == .authorized else {
            throw CalendarClientError.permissionDenied
        }
        guard !calendarIDs.isEmpty, start <= end else {
            return []
        }
        let targetIDs = Set(calendarIDs)
        return lock.withLock {
            let calendars = eventStore.calendars(for: .event).filter {
                targetIDs.contains($0.calendarIdentifier)
            }
            guard !calendars.isEmpty else {
                return []
            }
            let predicate = eventStore.predicateForEvents(
                withStart: start,
                end: end,
                calendars: calendars
            )
            return eventStore.events(matching: predicate).compactMap { event in
                Self.mapEvent(event)
            }
        }
        #else
        throw CalendarClientError.providerUnavailable
        #endif
    }

    #if canImport(EventKit)
    private static func mapEvent(_ event: EKEvent) -> ExternalCalendarEvent? {
        let rawIdentifier: String? = event.eventIdentifier
        let eventCalendar: EKCalendar? = event.calendar
        let startDate: Date? = event.startDate
        let endDate: Date? = event.endDate

        guard let identifier = rawIdentifier, !identifier.isEmpty,
              let calendar = eventCalendar,
              let startDate,
              let endDate else {
            return nil
        }

        let rawTitle: String? = event.title
        let trimmedTitle = (rawTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let notesText = (event.notes ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return ExternalCalendarEvent(
            eventIdentifier: identifier,
            calendarIdentifier: calendar.calendarIdentifier,
            provider: .appleEventKit,
            title: trimmedTitle.isEmpty ? "Calendar Event" : trimmedTitle,
            notes: notesText,
            startDate: startDate,
            endDate: endDate,
            isAllDay: event.isAllDay
        )
    }

    private static func hexString(from cgColor: CGColor?) -> String {
        guard let components = cgColor?.components else {
            return "#8B78FF"
        }
        let redValue: CGFloat
        let greenValue: CGFloat
        let blueValue: CGFloat

        if components.count >= 3 {
            redValue = components[0]
            greenValue = components[1]
            blueValue = components[2]
        } else if components.count == 2 {
            redValue = components[0]
            greenValue = components[0]
            blueValue = components[0]
        } else {
            return "#8B78FF"
        }

        let red = Int((min(max(redValue, 0), 1) * 255).rounded())
        let green = Int((min(max(greenValue, 0), 1) * 255).rounded())
        let blue = Int((min(max(blueValue, 0), 1) * 255).rounded())
        return String(format: "#%02X%02X%02X", red, green, blue)
    }
    #endif
}

/// Abstraction over Google Calendar account linking and event discovery.
public protocol GoogleCalendarClientProtocol: Sendable {
    func connectAccount(email: String) async throws -> [ExternalCalendarDescriptor]
    func fetchEvents(
        accountEmail: String,
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent]
    func disconnectAccount(email: String) async
}

/// Offline-safe Google Calendar client validating addresses and returning deterministic feeds.
public struct LocalGoogleCalendarClient: GoogleCalendarClientProtocol, Sendable {
    public init() {}

    public func connectAccount(email: String) async throws -> [ExternalCalendarDescriptor] {
        let normalized = try validateEmail(email)
        return [
            ExternalCalendarDescriptor(
                id: "google-\(normalized)-primary", provider: .googleCalendar,
                accountEmail: normalized, title: "Primary", colorHex: "#8B78FF", isPrimary: true
            ),
            ExternalCalendarDescriptor(
                id: "google-\(normalized)-work", provider: .googleCalendar,
                accountEmail: normalized, title: "Work Studio", colorHex: "#47C983", isPrimary: false
            ),
            ExternalCalendarDescriptor(
                id: "google-\(normalized)-family", provider: .googleCalendar,
                accountEmail: normalized, title: "Family & Shared", colorHex: "#FFB36B", isPrimary: false
            )
        ]
    }

    public func fetchEvents(
        accountEmail: String,
        calendarIDs: [String],
        from start: Date,
        to end: Date
    ) async throws -> [ExternalCalendarEvent] {
        let normalized = try validateEmail(accountEmail)
        guard !calendarIDs.isEmpty, start <= end else {
            return []
        }

        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: start)
        let events = Set(calendarIDs).sorted().flatMap { calendarID in
            sampleEvents(
                forCalendarID: calendarID,
                normalizedEmail: normalized,
                dayStart: dayStart,
                calendar: calendar
            )
        }
        return events.filter { $0.endDate >= start && $0.startDate <= end }
    }

    private func validateEmail(_ email: String) throws -> String {
        switch CalendarEmailValidator.validate(email) {
        case .success(let validEmail):
            return validEmail
        case .failure:
            throw CalendarClientError.invalidAccountEmail
        }
    }

    public func disconnectAccount(email: String) async {}

    private struct SampleEventSpec {
        let suffix: String
        let title: String
        let notes: String
        let hour: Int
        let minute: Int
        let durationMinutes: Int
    }

    private func sampleEvents(
        forCalendarID calendarID: String,
        normalizedEmail: String,
        dayStart: Date,
        calendar: Calendar
    ) -> [ExternalCalendarEvent] {
        let primaryID = "google-\(normalizedEmail)-primary"
        let workID = "google-\(normalizedEmail)-work"
        let familyID = "google-\(normalizedEmail)-family"

        let specs: [SampleEventSpec]
        if calendarID == primaryID {
            specs = [
                SampleEventSpec(
                    suffix: "checkin", title: "Morning Check-in",
                    notes: "Synced from Google Primary calendar.", hour: 9, minute: 0, durationMinutes: 30
                )
            ]
        } else if calendarID == workID || calendarID == "google-work" {
            specs = [
                SampleEventSpec(
                    suffix: "standup", title: "Studio Standup",
                    notes: "Quick team sync via Google Calendar.", hour: 10, minute: 0, durationMinutes: 30
                ),
                SampleEventSpec(
                    suffix: "review", title: "Design Critique",
                    notes: "Review sprint prototypes together.", hour: 14, minute: 0, durationMinutes: 45
                )
            ]
        } else if calendarID == familyID {
            specs = [
                SampleEventSpec(
                    suffix: "dinner", title: "Family Dinner Prep",
                    notes: "Shared household calendar reminder.", hour: 18, minute: 0, durationMinutes: 45
                )
            ]
        } else {
            specs = []
        }

        return specs.map { spec in
            makeEvent(spec: spec, calendarID: calendarID, dayStart: dayStart, calendar: calendar)
        }
    }

    private func makeEvent(
        spec: SampleEventSpec,
        calendarID: String,
        dayStart: Date,
        calendar: Calendar
    ) -> ExternalCalendarEvent {
        let start = calendar.date(
            bySettingHour: spec.hour,
            minute: spec.minute,
            second: 0,
            of: dayStart
        ) ?? dayStart
        let end = start.addingTimeInterval(TimeInterval(spec.durationMinutes * 60))
        return ExternalCalendarEvent(
            eventIdentifier: "\(calendarID)-\(spec.suffix)",
            calendarIdentifier: calendarID,
            provider: .googleCalendar,
            title: spec.title,
            notes: spec.notes,
            startDate: start,
            endDate: end,
            isAllDay: false
        )
    }
}
