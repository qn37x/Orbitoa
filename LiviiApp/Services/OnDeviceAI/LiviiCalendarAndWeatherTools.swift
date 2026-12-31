import Foundation

/// Canonical serialized response for `list_calendar_events` matching frozen contract v4.1.
public struct LiviiCalendarEventsResult: Equatable, Sendable {
    public struct CalendarSummary: Equatable, Sendable {
        public let ref: String
        public let name: String
        public let provider: String
        public let isWritable: Bool

        public init(ref: String, name: String, provider: String, isWritable: Bool) {
            self.ref = ref
            self.name = name
            self.provider = provider
            self.isWritable = isWritable
        }

        public var dictionaryRepresentation: [String: Any] {
            ["ref": ref, "name": name, "provider": provider, "isWritable": isWritable]
        }
    }

    public struct EventSummary: Equatable, Sendable {
        public let ref: String
        public let title: String
        public let startISO: String
        public let endISO: String
        public let calendarRef: String
        public let isAllDay: Bool

        public init(
            ref: String,
            title: String,
            startISO: String,
            endISO: String,
            calendarRef: String,
            isAllDay: Bool = false
        ) {
            self.ref = ref
            self.title = title
            self.startISO = startISO
            self.endISO = endISO
            self.calendarRef = calendarRef
            self.isAllDay = isAllDay
        }

        public var dictionaryRepresentation: [String: Any] {
            [
                "ref": ref,
                "title": title,
                "startISO": startISO,
                "endISO": endISO,
                "calendarRef": calendarRef,
                "isAllDay": isAllDay
            ]
        }
    }

    public let calendars: [CalendarSummary]
    public let events: [EventSummary]

    public init(calendars: [CalendarSummary] = [], events: [EventSummary] = []) {
        self.calendars = calendars
        self.events = events
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "calendars": calendars.map(\.dictionaryRepresentation),
            "eventCount": events.count,
            "events": events.map(\.dictionaryRepresentation)
        ]
    }
}

/// Canonical serialized response for `propose_calendar_changes` matching frozen contract v4.1.
public struct LiviiProposedCalendarPlan: Equatable, Sendable {
    public let status: String
    public let planTitle: String
    public let operationCount: Int
    public let summary: String

    public init(
        status: String = "changes_preview_ready",
        planTitle: String,
        operationCount: Int,
        summary: String
    ) {
        let trimmed = planTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        self.status = status
        self.planTitle = trimmed.isEmpty ? "Calendar Changes" : trimmed
        self.operationCount = max(0, operationCount)
        self.summary = summary
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "status": status,
            "planTitle": planTitle,
            "operationCount": operationCount,
            "summary": summary
        ]
    }
}

/// Decoded payload for `propose_calendar_changes` supporting JSON string or array operations.
public struct LiviiDecodedCalendarChangesPayload: Decodable, Equatable, Sendable {
    public let planTitle: String
    public let operationsJSON: String
    public let operationCount: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: LiviiFlexibleCodingKey.self)
        let title = Self.decodeFirstString(
            from: container,
            keys: ["planTitle", "plan_title", "title"]
        ) ?? "Calendar Changes"
        self.planTitle = title

        if let rawJSON = Self.decodeFirstString(
            from: container,
            keys: ["operations_json", "operationsJson", "changes_json"]
        ) {
            self.operationsJSON = rawJSON
            self.operationCount = Self.countJSONOperations(in: rawJSON)
        } else {
            self.operationsJSON = "[]"
            self.operationCount = 0
        }
    }

    private static func decodeFirstString(
        from container: KeyedDecodingContainer<LiviiFlexibleCodingKey>,
        keys: [String]
    ) -> String? {
        for key in keys {
            if let value = try? container.decodeIfPresent(String.self, forKey: LiviiFlexibleCodingKey(key)) {
                return value
            }
        }
        return nil
    }

    private static func countJSONOperations(in rawJSON: String) -> Int {
        guard let data = rawJSON.data(using: .utf8),
              let array = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
            return 0
        }
        return array.count
    }
}

/// Canonical serialized response for `get_weather` matching frozen contract v4.1.
public struct LiviiWeatherResult: Equatable, Sendable {
    public let location: String
    public let alerts: [String]
    public let hourly: [[String: String]]

    public init(
        location: String = "Current Location",
        alerts: [String] = [],
        hourly: [[String: String]] = []
    ) {
        let trimmed = location.trimmingCharacters(in: .whitespacesAndNewlines)
        self.location = trimmed.isEmpty ? "Current Location" : trimmed
        self.alerts = alerts
        self.hourly = hourly
    }

    public var dictionaryRepresentation: [String: Any] {
        [
            "location": location,
            "alerts": alerts,
            "hourly": hourly
        ]
    }
}

public extension LiviiToolCatalog {
    /// Enforces `enable_thinking: false` for all thinking-capable models per frozen contract v4.1.
    static func makeMLXAdditionalContext(
        for descriptor: LiviiModelDescriptor
    ) -> [String: any Sendable]? {
        descriptor.supportsThinkingToggle ? ["enable_thinking": false] : nil
    }

    static func listCalendarEventsToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "startISO": schemaProperty("string", description: "Optional ISO start."),
            "endISO": schemaProperty("string", description: "Optional ISO end."),
            "provider": schemaProperty("string", description: "apple|google|all"),
            "calendarId": schemaProperty("string", description: "Optional calendar ref/ID.")
        ]
        return makeFunctionToolSpec(
            name: "list_calendar_events",
            description: "List Apple/Google calendars and events in a range.",
            properties: properties
        )
    }

    static func proposeCalendarChangesToolSpec() -> [String: any Sendable] {
        let opSignature =
            "JSON array of ops: "
            + "create_event(title,startISO,endISO,calendarRef?,isAllDay?,location?,notes?,recurrence?), "
            + "update_event(ref,title?,startISO?,endISO?,calendarRef?,isAllDay?,location?,notes?,recurrence?), "
            + "delete_event(ref), link_task(taskRef,eventRef,calendarRef?)."
        let properties: [String: any Sendable] = [
            "planTitle": schemaProperty("string", description: "Short change title."),
            "operations_json": schemaProperty("string", description: opSignature)
        ]
        return makeFunctionToolSpec(
            name: "propose_calendar_changes",
            description: "Propose Apple/Google calendar edits for 1-tap confirmation.",
            properties: properties,
            required: ["planTitle", "operations_json"]
        )
    }

    static func getWeatherToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "location": schemaProperty("string", description: "Optional place name."),
            "startISO": schemaProperty("string", description: "Optional ISO start."),
            "endISO": schemaProperty("string", description: "Optional ISO end.")
        ]
        return makeFunctionToolSpec(
            name: "get_weather",
            description: "Get WeatherKit forecast and severe alerts.",
            properties: properties
        )
    }

    static func createTaskToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "title": schemaProperty("string", description: "Task title."),
            "emoji": schemaProperty("string", description: "Single emoji."),
            "colorHex": schemaProperty("string", description: "Pastel hex."),
            "durationMinutes": schemaProperty("integer", description: "Duration (min)."),
            "scheduledStartISO": schemaProperty("string", description: "Optional ISO-8601 start."),
            "subtasks": stringArrayProperty(description: "Optional 3-6 steps.")
        ]
        return makeFunctionToolSpec(
            name: "create_task",
            description: "Create a single new task.",
            properties: properties,
            required: ["title"]
        )
    }

    static func addSubtasksToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "taskId": schemaProperty("string", description: "Task UUID."),
            "steps": stringArrayProperty(description: "Steps to append.")
        ]
        return makeFunctionToolSpec(
            name: "add_subtasks_to_task",
            description: "Append subtasks to a task UUID.",
            properties: properties,
            required: ["taskId", "steps"]
        )
    }

    static func listTodayTasksToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "startISO": schemaProperty("string", description: "Optional ISO start."),
            "endISO": schemaProperty("string", description: "Optional ISO end.")
        ]
        return makeFunctionToolSpec(
            name: "list_today_tasks",
            description: "List tasks/blocks in a date range to prevent overlaps.",
            properties: properties
        )
    }

    static func createActionPlanToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "planTitle": schemaProperty("string", description: "Plan title."),
            "tasksJSON": schemaProperty(
                "string",
                description: "JSON array: {title,emoji,priority,durationMinutes,subtasks}."
            )
        ]
        return makeFunctionToolSpec(
            name: "create_action_plan",
            description: "Propose a brand-new multi-task plan (2-6 tasks).",
            properties: properties,
            required: ["planTitle", "tasksJSON"]
        )
    }

    static func getWorkspaceSnapshotToolSpec() -> [String: any Sendable] {
        let properties: [String: any Sendable] = [
            "scope": schemaProperty("string", description: "active|all|today|inbox")
        ]
        return makeFunctionToolSpec(
            name: "get_workspace_snapshot",
            description: "Read lists (L1..) and tasks (T1..) before editing.",
            properties: properties
        )
    }

    static func proposeWorkspaceChangesToolSpec() -> [String: any Sendable] {
        let opSignature =
            "JSON array of ops: create_list(tempId,name,emoji?,category?), "
            + "update_list(ref,name?,isPinned?), delete_list(ref,targetListRef?), "
            + "move_task(ref,targetListRef), update_task(ref,title?,priority?,durationMinutes?,section?), "
            + "add_subtasks(ref,steps), complete_task(ref), reopen_task(ref), "
            + "merge_tasks(ref,secondaryRefs,title?), delete_task(ref), reorder_tasks(secondaryRefs), "
            + "convert_to_routine(ref,title?,steps?), "
            + "create_task(title,targetListRef?,priority?,durationMinutes?,subtasks?)."
        let properties: [String: any Sendable] = [
            "planTitle": schemaProperty("string", description: "Short change title."),
            "operations_json": schemaProperty("string", description: opSignature)
        ]
        return makeFunctionToolSpec(
            name: "propose_workspace_changes",
            description: "Propose atomic list/task edits for 1-tap confirmation.",
            properties: properties,
            required: ["planTitle", "operations_json"]
        )
    }
}

public extension LiviiTaskStoreServing {
    func listCalendarEvents(
        startISO: String?,
        endISO: String?,
        provider: String?,
        calendarId: String?
    ) async throws -> LiviiCalendarEventsResult {
        _ = (startISO, endISO, provider, calendarId)
        return LiviiCalendarEventsResult()
    }
    func proposeCalendarChanges(
        planTitle: String,
        operationsJSON: String
    ) async throws -> LiviiProposedCalendarPlan {
        let count: Int
        if let data = operationsJSON.data(using: .utf8),
           let array = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] {
            count = array.count
        } else {
            count = 0
        }
        return LiviiProposedCalendarPlan(
            planTitle: planTitle,
            operationCount: count,
            summary: "\(count) calendar \(count == 1 ? "change" : "changes")"
        )
    }
    func getWeather(
        location: String?,
        startISO: String?,
        endISO: String?
    ) async throws -> LiviiWeatherResult {
        _ = (startISO, endISO)
        return LiviiWeatherResult(location: location ?? "Current Location")
    }
}
