import Foundation

/// Outcome counts produced by a calendar synchronization pass.
public struct CalendarSyncSummary: Equatable, Sendable {
    public let importedCount: Int
    public let updatedCount: Int
    public let skippedCount: Int
    public let syncedAt: Date

    public var totalProcessed: Int {
        importedCount + updatedCount + skippedCount
    }

    public init(
        importedCount: Int = 0,
        updatedCount: Int = 0,
        skippedCount: Int = 0,
        syncedAt: Date = Date()
    ) {
        self.importedCount = max(0, importedCount)
        self.updatedCount = max(0, updatedCount)
        self.skippedCount = max(0, skippedCount)
        self.syncedAt = syncedAt
    }
}

/// Value-type blueprint for inserting a new `OrbitoaTask` from an external calendar event.
public struct CalendarTaskDraft: Equatable, Sendable {
    public let calendarEventIdentifier: String
    public let title: String
    public let notes: String
    public let emoji: String
    public let badgeColor: OrbitoaBadgeColor
    public let section: TimeOfDaySection
    public let scheduledDate: Date
    public let startTime: Date
    public let durationMinutes: Int
    public let categoryName: String

    public init(
        calendarEventIdentifier: String,
        title: String,
        notes: String,
        emoji: String,
        badgeColor: OrbitoaBadgeColor,
        section: TimeOfDaySection,
        scheduledDate: Date,
        startTime: Date,
        durationMinutes: Int,
        categoryName: String
    ) {
        self.calendarEventIdentifier = calendarEventIdentifier
        self.title = title
        self.notes = notes
        self.emoji = emoji
        self.badgeColor = badgeColor
        self.section = section
        self.scheduledDate = scheduledDate
        self.startTime = startTime
        self.durationMinutes = durationMinutes
        self.categoryName = categoryName
    }
}

/// Value-type mutation descriptor for updating an existing synced `OrbitoaTask`.
public struct CalendarTaskUpdate: Equatable, Sendable {
    public let existingTaskID: UUID
    public let calendarEventIdentifier: String
    public let title: String
    public let notes: String
    public let badgeColor: OrbitoaBadgeColor
    public let section: TimeOfDaySection
    public let scheduledDate: Date
    public let startTime: Date
    public let durationMinutes: Int
    public let categoryName: String

    public init(
        existingTaskID: UUID,
        calendarEventIdentifier: String,
        title: String,
        notes: String,
        badgeColor: OrbitoaBadgeColor,
        section: TimeOfDaySection,
        scheduledDate: Date,
        startTime: Date,
        durationMinutes: Int,
        categoryName: String
    ) {
        self.existingTaskID = existingTaskID
        self.calendarEventIdentifier = calendarEventIdentifier
        self.title = title
        self.notes = notes
        self.badgeColor = badgeColor
        self.section = section
        self.scheduledDate = scheduledDate
        self.startTime = startTime
        self.durationMinutes = durationMinutes
        self.categoryName = categoryName
    }
}

/// Reconciliation output separating new inserts, changed updates, and skipped duplicates/filtered events.
public struct CalendarReconcilePlan: Equatable, Sendable {
    public let toInsert: [CalendarTaskDraft]
    public let toUpdate: [CalendarTaskUpdate]
    public let skippedCount: Int

    public init(
        toInsert: [CalendarTaskDraft] = [],
        toUpdate: [CalendarTaskUpdate] = [],
        skippedCount: Int = 0
    ) {
        self.toInsert = toInsert
        self.toUpdate = toUpdate
        self.skippedCount = max(0, skippedCount)
    }
}

/// Pure, deterministic reconciliation and normalization engine for external calendar events.
public enum CalendarSyncEngine: Sendable {
    public static let defaultColorHex = "#8B78FF"
    public static let allDayDefaultMinutes = 30
    public static let minimumDurationMinutes = 5
    public static let maximumDurationMinutes = 480

    /// Validates a `#RRGGBB` hex color string and returns an uppercased `#RRGGBB`, or `#8B78FF` on fallback.
    public static func normalizeColorHex(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let stripped = trimmed.hasPrefix("#") ? String(trimmed.dropFirst()) : trimmed
        guard stripped.count == 6, stripped.allSatisfy(\.isHexDigit) else {
            return defaultColorHex
        }
        return "#" + stripped.uppercased()
    }

    /// Computes event duration in minutes, defaulting all-day events to 30m and clamping within `5...480`.
    public static func durationMinutes(start: Date, end: Date, isAllDay: Bool) -> Int {
        if isAllDay {
            return allDayDefaultMinutes
        }
        let rawSeconds = end.timeIntervalSince(start)
        guard rawSeconds.isFinite, rawSeconds > 0 else {
            return minimumDurationMinutes
        }
        let rawMinutes = rawSeconds / 60.0
        let bounded = min(
            max(rawMinutes, Double(minimumDurationMinutes)),
            Double(maximumDurationMinutes)
        )
        return Int(bounded.rounded())
    }

    /// Maps a calendar provider and normalized hex color into Orbitoa's pastel `OrbitoaBadgeColor` palette.
    public static func badgeColor(for provider: CalendarProvider, colorHex: String) -> OrbitoaBadgeColor {
        let normalized = normalizeColorHex(colorHex)
        if let exact = OrbitoaBadgeColor.allCases.first(where: { $0.hexValue.uppercased() == normalized }) {
            return exact
        }
        guard let rgb = parseRGB(from: normalized) else {
            return provider == .appleEventKit ? .lavender : .mint
        }
        return mapRGBToBadgeColor(rgb, fallbackProvider: provider)
    }

    /// Produces a canonical deduplication key stored in `OrbitoaTask.calendarEventIdentifier`.
    public static func buildTaskKey(provider: CalendarProvider, eventIdentifier: String) -> String {
        let prefix = provider == .appleEventKit ? "apple" : "google"
        let trimmed = eventIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(prefix):\(trimmed)"
    }

    /// Reconciles external events against active `CalendarConnection` feeds and existing `OrbitoaTask` records.
    public static func reconcileEvents(
        _ events: [ExternalCalendarEvent],
        connections: [CalendarConnection],
        existingTasks: [OrbitoaTask],
        calendar: Calendar = .current
    ) -> CalendarReconcilePlan {
        let activeConnections = buildActiveConnectionLookup(from: connections)
        let existingTaskByKey = buildExistingTaskLookup(from: existingTasks)

        var toInsert: [CalendarTaskDraft] = []
        var toUpdate: [CalendarTaskUpdate] = []
        var skippedCount = 0
        var seenEventKeys: Set<String> = []

        for event in events {
            let trimmedEventID = event.eventIdentifier.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedEventID.isEmpty else {
                skippedCount += 1
                continue
            }

            let connKey = connectionLookupKey(provider: event.provider, calendarID: event.calendarIdentifier)
            guard let connection = activeConnections[connKey] else {
                skippedCount += 1
                continue
            }

            let taskKey = buildTaskKey(provider: event.provider, eventIdentifier: trimmedEventID)
            guard !seenEventKeys.contains(taskKey) else {
                skippedCount += 1
                continue
            }
            seenEventKeys.insert(taskKey)

            let draft = makeDraft(
                for: event,
                taskKey: taskKey,
                connection: connection,
                calendar: calendar
            )

            if let existing = existingTaskByKey[taskKey] {
                if let update = makeUpdateIfChanged(existing: existing, draft: draft) {
                    toUpdate.append(update)
                } else {
                    skippedCount += 1
                }
            } else {
                toInsert.append(draft)
            }
        }

        return CalendarReconcilePlan(
            toInsert: toInsert,
            toUpdate: toUpdate,
            skippedCount: skippedCount
        )
    }
}

private extension CalendarSyncEngine {
    struct RGBComponents {
        let red: Double
        let green: Double
        let blue: Double
    }

    static func connectionLookupKey(provider: CalendarProvider, calendarID: String) -> String {
        "\(provider.rawValue)|\(calendarID)"
    }

    static func buildActiveConnectionLookup(
        from connections: [CalendarConnection]
    ) -> [String: CalendarConnection] {
        var lookup: [String: CalendarConnection] = [:]
        for connection in connections where connection.isEnabled && connection.isVisibleInTimeline {
            let key = connectionLookupKey(
                provider: connection.provider,
                calendarID: connection.calendarIdentifier
            )
            if lookup[key] == nil {
                lookup[key] = connection
            }
        }
        return lookup
    }

    static func buildExistingTaskLookup(from tasks: [OrbitoaTask]) -> [String: OrbitoaTask] {
        var lookup: [String: OrbitoaTask] = [:]
        for task in tasks {
            guard let key = task.calendarEventIdentifier, !key.isEmpty else {
                continue
            }
            if lookup[key] == nil {
                lookup[key] = task
            }
        }
        return lookup
    }

    static func makeDraft(
        for event: ExternalCalendarEvent,
        taskKey: String,
        connection: CalendarConnection,
        calendar: Calendar
    ) -> CalendarTaskDraft {
        let trimmedTitle = event.title.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmedTitle.isEmpty ? "Calendar Event" : trimmedTitle
        let notes = event.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let scheduledDate = calendar.startOfDay(for: event.startDate)
        let startTime: Date
        if event.isAllDay {
            startTime = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: scheduledDate) ?? scheduledDate
        } else {
            startTime = event.startDate
        }
        let hour = calendar.component(.hour, from: startTime)
        let section = TimeOfDaySection.section(forHour: hour)
        let minutes = durationMinutes(start: event.startDate, end: event.endDate, isAllDay: event.isAllDay)
        let color = badgeColor(for: event.provider, colorHex: connection.colorHex)
        let emoji = event.provider == .appleEventKit ? "📅" : "🗓️"
        let categoryTitle = connection.calendarTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        return CalendarTaskDraft(
            calendarEventIdentifier: taskKey,
            title: title,
            notes: notes,
            emoji: emoji,
            badgeColor: color,
            section: section,
            scheduledDate: scheduledDate,
            startTime: startTime,
            durationMinutes: minutes,
            categoryName: categoryTitle.isEmpty ? event.provider.displayName : categoryTitle
        )
    }

    static func makeUpdateIfChanged(
        existing: OrbitoaTask,
        draft: CalendarTaskDraft
    ) -> CalendarTaskUpdate? {
        let hasChanges = existing.title != draft.title
            || existing.notes != draft.notes
            || existing.badgeColor != draft.badgeColor
            || existing.section != draft.section
            || existing.scheduledDate != draft.scheduledDate
            || existing.startTime != draft.startTime
            || existing.durationMinutes != draft.durationMinutes
            || existing.categoryName != draft.categoryName

        guard hasChanges else {
            return nil
        }

        return CalendarTaskUpdate(
            existingTaskID: existing.id,
            calendarEventIdentifier: draft.calendarEventIdentifier,
            title: draft.title,
            notes: draft.notes,
            badgeColor: draft.badgeColor,
            section: draft.section,
            scheduledDate: draft.scheduledDate,
            startTime: draft.startTime,
            durationMinutes: draft.durationMinutes,
            categoryName: draft.categoryName
        )
    }

    static func parseRGB(from normalizedHex: String) -> RGBComponents? {
        let hexBody = String(normalizedHex.dropFirst())
        var value: UInt64 = 0
        guard Scanner(string: hexBody).scanHexInt64(&value) else {
            return nil
        }
        return RGBComponents(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0
        )
    }

    static func mapRGBToBadgeColor(
        _ rgb: RGBComponents,
        fallbackProvider: CalendarProvider
    ) -> OrbitoaBadgeColor {
        let maxChannel = max(rgb.red, rgb.green, rgb.blue)
        let minChannel = min(rgb.red, rgb.green, rgb.blue)
        let delta = maxChannel - minChannel
        guard delta > 0.08 else {
            return fallbackProvider == .appleEventKit ? .cream : .sage
        }

        let hueDegrees = computeHueDegrees(rgb: rgb, maxChannel: maxChannel, delta: delta)
        return badgeColor(forHueDegrees: hueDegrees)
    }

    static func computeHueDegrees(
        rgb: RGBComponents,
        maxChannel: Double,
        delta: Double
    ) -> Double {
        let rawHue: Double
        if maxChannel == rgb.red {
            rawHue = ((rgb.green - rgb.blue) / delta).truncatingRemainder(dividingBy: 6.0)
        } else if maxChannel == rgb.green {
            rawHue = ((rgb.blue - rgb.red) / delta) + 2.0
        } else {
            rawHue = ((rgb.red - rgb.green) / delta) + 4.0
        }
        let degrees = rawHue * 60.0
        return degrees < 0 ? degrees + 360.0 : degrees
    }

    static func badgeColor(forHueDegrees hue: Double) -> OrbitoaBadgeColor {
        switch hue {
        case 0..<25:
            return .peach
        case 25..<65:
            return .butter
        case 65..<135:
            return .sage
        case 135..<185:
            return .mint
        case 185..<245:
            return .sky
        case 245..<310:
            return .lavender
        default:
            return .blush
        }
    }
}
