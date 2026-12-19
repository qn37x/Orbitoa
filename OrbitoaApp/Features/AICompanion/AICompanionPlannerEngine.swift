import Foundation

/// Pure, deterministic rule-based planner converting brain dumps into non-overlapping schedules.
public enum AICompanionPlannerEngine {
    public static let maxTaskCount = 10
    public static let defaultBufferMinutes = 5
    public static let defaultDayEndHour = 22

    private struct TimeIntervalBlock {
        let start: Date
        let end: Date
    }

    private struct SlotSearchContext {
        let dayStart: Date
        let cursor: Date
        let busyIntervals: [TimeIntervalBlock]
        let calendar: Calendar
    }

    /// Splits a multi-task brain dump on newlines, semicolons, transitions, bullets, and commas.
    public static func splitBrainDumpSegments(_ input: String) -> [String] {
        let normalized = input
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !normalized.isEmpty else {
            return []
        }

        let lines = normalized.components(separatedBy: "\n")
        var segments: [String] = []

        for rawLine in lines {
            let unbulleted = stripBulletPrefix(from: rawLine)
            guard !unbulleted.isEmpty else { continue }

            let clauses = splitClauses(in: unbulleted)
            for clause in clauses {
                let cleaned = stripBulletPrefix(from: clause)
                    .trimmingCharacters(in: CharacterSet(charactersIn: " \t.;"))
                if !cleaned.isEmpty {
                    segments.append(cleaned)
                    if segments.count >= maxTaskCount {
                        return segments
                    }
                }
            }
        }

        return segments
    }

    /// Builds a warm assistant response with non-overlapping task proposals or a reshuffle action.
    public static func buildSchedulePlan(
        from input: String,
        referenceDate: Date = Date(),
        existingTasks: [OrbitoaTask] = [],
        calendar: Calendar = .current
    ) -> AICompanionPlanResult {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let prompt = "Share whatever is swirling in your head—tasks, errands, or rough times—"
                + "and I'll turn it into a gentle plan."
            return AICompanionPlanResult(replyText: prompt, orbMood: .idle)
        }

        if isReshuffleIntent(trimmed) {
            return buildReshufflePlan(
                referenceDate: referenceDate,
                existingTasks: existingTasks,
                calendar: calendar
            )
        }

        if isConversationalOnly(trimmed) {
            return buildConversationalReply(for: trimmed)
        }

        let segments = effectiveSegments(for: trimmed)
        let proposals = scheduleSegments(
            segments,
            referenceDate: referenceDate,
            existingTasks: existingTasks,
            calendar: calendar
        )

        guard !proposals.isEmpty else {
            let fallback = "I'm ready whenever you are. Try listing one or two things to tackle, "
                + "like \"Pay bills, then walk for 20m\"."
            return AICompanionPlanResult(replyText: fallback, orbMood: .idle)
        }

        return AICompanionPlanResult(
            replyText: buildProposalReply(for: proposals),
            proposals: proposals,
            orbMood: .happy
        )
    }
}

private extension AICompanionPlannerEngine {
    static let reshuffleKeywords = [
        "reshuffle",
        "behind schedule",
        "running behind",
        "running late",
        "move my tasks",
        "reorganize my day",
        "shift my tasks",
        "repack my day"
    ]

    static let greetingTokens: Set<String> = [
        "hi", "hello", "hey", "hiya", "good morning", "good afternoon", "good evening"
    ]

    static let gratitudeTokens: Set<String> = [
        "thanks", "thank you", "thx", "ty", "awesome", "great", "perfect"
    ]

    static func isReshuffleIntent(_ text: String) -> Bool {
        let lower = text.lowercased()
        return reshuffleKeywords.contains { lower.contains($0) }
    }

    static func isConversationalOnly(_ text: String) -> Bool {
        let trimmed = text
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines))
        return greetingTokens.contains(trimmed) || gratitudeTokens.contains(trimmed)
    }

    static func buildConversationalReply(for text: String) -> AICompanionPlanResult {
        let cleaned = text
            .lowercased()
            .trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespacesAndNewlines))
        if gratitudeTokens.contains(cleaned) {
            let reply = "You've got this—one calm step at a time. "
                + "Drop another thought whenever you need a hand."
            return AICompanionPlanResult(replyText: reply, orbMood: .happy)
        }
        let greeting = "Hey there! Tell me what's on your mind—even messy lists work—"
            + "and I'll shape them into gentle blocks."
        return AICompanionPlanResult(replyText: greeting, orbMood: .waving)
    }

    static func effectiveSegments(for trimmedInput: String) -> [String] {
        let lower = trimmedInput.lowercased()
        let starterPlans: [String: [String]] = [
            "plan my afternoon": [
                "Answer priority emails for 20 minutes",
                "Focused work block for 45 minutes",
                "Take a mindful walk for 15 minutes"
            ],
            "plan my morning": [
                "Morning hydration and stretch for 15 minutes",
                "Plan top priorities for 15 minutes",
                "Deep focus block for 45 minutes"
            ],
            "plan my evening": [
                "Tidy kitchen for 20 minutes",
                "Prep tomorrow's essentials for 15 minutes",
                "Screen-free wind down for 20 minutes"
            ],
            "plan my day": [
                "Review priorities for 15 minutes",
                "Deep focus block for 45 minutes",
                "Movement recharge for 20 minutes"
            ]
        ]

        let normalized = lower.trimmingCharacters(in: .punctuationCharacters)
        if let starter = starterPlans[normalized] {
            return starter
        }
        return splitBrainDumpSegments(trimmedInput)
    }

    static func buildReshufflePlan(
        referenceDate: Date,
        existingTasks: [OrbitoaTask],
        calendar: Calendar
    ) -> AICompanionPlanResult {
        let slots = TodayReshuffleEngine.computeReshuffleSlots(
            for: existingTasks,
            startingAt: referenceDate,
            bufferMinutes: defaultBufferMinutes,
            dayEndHour: defaultDayEndHour,
            calendar: calendar
        )

        guard !slots.isEmpty else {
            let emptyReply = "No remaining timed tasks are left on today's timeline, "
                + "so you have a clean slate. Want to brain dump what's next?"
            return AICompanionPlanResult(replyText: emptyReply, orbMood: .happy)
        }

        let movedTomorrow = slots.filter(\.movedToNextDay).count
        let taskWord = slots.count == 1 ? "task" : "tasks"
        var reply = "No stress—days shift. I can gently repack \(slots.count) remaining \(taskWord) "
            + "from now with 5-minute breathers."
        if movedTomorrow > 0 {
            let tomorrowWord = movedTomorrow == 1 ? "task" : "tasks"
            reply += " \(movedTomorrow) \(tomorrowWord) will roll into tomorrow morning "
                + "so tonight stays restful."
        }

        return AICompanionPlanResult(
            replyText: reply,
            proposals: [],
            suggestedAction: .reshuffleDay(slots: slots, isApplied: false),
            orbMood: .happy
        )
    }

    static func buildProposalReply(for proposals: [AICompanionProposedTask]) -> String {
        if proposals.count == 1, let first = proposals.first {
            return "Here is a gentle block for \"\(first.title)\" with \(first.subtasks.count) "
                + "bite-sized steps whenever you're ready."
        }
        return "I turned your brain dump into \(proposals.count) calm, spaced-out blocks "
            + "with 5-minute buffers between them."
    }

    static func scheduleSegments(
        _ segments: [String],
        referenceDate: Date,
        existingTasks: [OrbitoaTask],
        calendar: Calendar
    ) -> [AICompanionProposedTask] {
        var busyIntervals = collectBusyIntervals(
            from: existingTasks,
            referenceDate: referenceDate,
            calendar: calendar
        )
        var cursor = referenceDate
        let dayStart = calendar.startOfDay(for: referenceDate)
        var proposals: [AICompanionProposedTask] = []

        for segment in segments {
            let parsed = TaskBreakdownEngine.parseVoiceTranscript(segment)
            guard !parsed.title.isEmpty else { continue }

            let style = TaskBreakdownEngine.inferVisualStyle(forTitle: parsed.title)
            let steps = TaskBreakdownEngine.suggestSubtasks(forTitle: parsed.title)
            let duration = max(5, parsed.durationMinutes)

            let searchContext = SlotSearchContext(
                dayStart: dayStart,
                cursor: cursor,
                busyIntervals: busyIntervals,
                calendar: calendar
            )
            let slotStart = resolveSlotStart(
                parsed: parsed,
                durationMinutes: duration,
                context: searchContext
            )

            let slotEnd = slotStart.addingTimeInterval(TimeInterval(duration * 60))
            busyIntervals.append(TimeIntervalBlock(start: slotStart, end: slotEnd))
            busyIntervals.sort { $0.start < $1.start }

            if parsed.suggestedHour == nil && parsed.section == .anytime {
                cursor = slotEnd.addingTimeInterval(TimeInterval(defaultBufferMinutes * 60))
            } else if slotStart <= cursor && slotEnd >= cursor {
                cursor = slotEnd.addingTimeInterval(TimeInterval(defaultBufferMinutes * 60))
            }

            let resolvedHour = calendar.component(.hour, from: slotStart)
            let resolvedSection = TimeOfDaySection.section(forHour: resolvedHour)

            proposals.append(
                AICompanionProposedTask(
                    title: parsed.title,
                    emoji: style.emoji,
                    badgeColor: style.color,
                    section: resolvedSection,
                    durationMinutes: duration,
                    suggestedStartTime: slotStart,
                    subtasks: steps,
                    isAccepted: false
                )
            )
        }

        return proposals
    }

    private static func collectBusyIntervals(
        from tasks: [OrbitoaTask],
        referenceDate: Date,
        calendar: Calendar
    ) -> [TimeIntervalBlock] {
        tasks.compactMap { task in
            guard !task.isCompleted, let start = task.startTime else {
                return nil
            }
            guard calendar.isDate(start, inSameDayAs: referenceDate) else {
                return nil
            }
            let end = start.addingTimeInterval(TimeInterval(max(1, task.durationMinutes) * 60))
            return TimeIntervalBlock(start: start, end: end)
        }
        .sorted { $0.start < $1.start }
    }

    private static func resolveSlotStart(
        parsed: TaskParsedVoiceDraft,
        durationMinutes: Int,
        context: SlotSearchContext
    ) -> Date {
        let explicitMode = parsed.suggestedHour != nil
        let initialAnchor: Date

        if let hour = parsed.suggestedHour {
            initialAnchor = context.calendar.date(
                bySettingHour: hour,
                minute: parsed.suggestedMinute ?? 0,
                second: 0,
                of: context.dayStart
            ) ?? context.cursor
        } else if parsed.section != .anytime, let sectionHour = parsed.section.defaultStartHour {
            let sectionStart = context.calendar.date(
                bySettingHour: sectionHour,
                minute: 0,
                second: 0,
                of: context.dayStart
            ) ?? context.cursor
            initialAnchor = max(context.cursor, sectionStart)
        } else {
            initialAnchor = context.cursor
        }

        return findNonOverlappingStart(
            from: initialAnchor,
            durationMinutes: durationMinutes,
            busyIntervals: context.busyIntervals,
            allowDayRollover: !explicitMode,
            calendar: context.calendar
        )
    }

    private static func findNonOverlappingStart(
        from initialStart: Date,
        durationMinutes: Int,
        busyIntervals: [TimeIntervalBlock],
        allowDayRollover: Bool,
        calendar: Calendar
    ) -> Date {
        let bufferSeconds = TimeInterval(defaultBufferMinutes * 60)
        let durationSeconds = TimeInterval(durationMinutes * 60)
        var candidate = initialStart

        while true {
            var candidateEnd = candidate.addingTimeInterval(durationSeconds)
            if allowDayRollover {
                let candidateDayStart = calendar.startOfDay(for: candidate)
                let dayEnd = calendar.date(byAdding: .hour, value: defaultDayEndHour, to: candidateDayStart)
                    ?? candidateEnd
                if candidateEnd > dayEnd {
                    let nextDay = calendar.date(byAdding: .day, value: 1, to: candidateDayStart)
                        ?? candidateDayStart
                    let morningHour = TimeOfDaySection.morning.defaultStartHour ?? 8
                    candidate = calendar.date(byAdding: .hour, value: morningHour, to: nextDay) ?? nextDay
                    candidateEnd = candidate.addingTimeInterval(durationSeconds)
                }
            }

            if let conflict = busyIntervals.first(where: { interval in
                candidate < interval.end && candidateEnd > interval.start
            }) {
                candidate = conflict.end.addingTimeInterval(bufferSeconds)
                continue
            }
            return candidate
        }
    }

    static func stripBulletPrefix(from line: String) -> String {
        var result = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let bulletPattern = #"^(?:[-*•]+|\d+[.)]|\[[xX ]\])\s*"#
        if let regex = try? NSRegularExpression(pattern: bulletPattern) {
            let range = NSRange(result.startIndex..., in: result)
            if let match = regex.firstMatch(in: result, range: range),
               let swiftRange = Range(match.range, in: result) {
                result.removeSubrange(swiftRange)
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func splitClauses(in line: String) -> [String] {
        let pattern = #"(?i)\s*;\s*|\s+and\s+then\s+|\s+then\s+|(?<!\d)\s*,\s*(?!\d)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return [line]
        }
        let fullRange = NSRange(line.startIndex..., in: line)
        let matches = regex.matches(in: line, range: fullRange)
        guard !matches.isEmpty else {
            return [line]
        }

        var parts: [String] = []
        var currentIndex = line.startIndex
        for match in matches {
            if let range = Range(match.range, in: line) {
                parts.append(String(line[currentIndex..<range.lowerBound]))
                currentIndex = range.upperBound
            }
        }
        parts.append(String(line[currentIndex..<line.endIndex]))
        return parts
    }
}
