import SwiftUI

/// OLED task card row supporting both Calendar List mode (left icon) and Timeline mode (right icon).
public struct TodayTaskRowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let task: NebliiTask
    public let use24Hour: Bool
    public let layoutMode: TodayGroupingMode
    public let onToggleComplete: () -> Void
    public let onSelect: () -> Void
    public let onStartFocus: () -> Void
    public let onMoveSection: (TimeOfDaySection) -> Void
    public let onMoveToTomorrow: () -> Void
    public let onReschedule: () -> Void

    public init(
        task: NebliiTask,
        use24Hour: Bool = false,
        layoutMode: TodayGroupingMode = .list,
        onToggleComplete: @escaping () -> Void,
        onSelect: @escaping () -> Void,
        onStartFocus: @escaping () -> Void = {},
        onMoveSection: @escaping (TimeOfDaySection) -> Void = { _ in },
        onMoveToTomorrow: @escaping () -> Void = {},
        onReschedule: @escaping () -> Void = {}
    ) {
        self.task = task
        self.use24Hour = use24Hour
        self.layoutMode = layoutMode
        self.onToggleComplete = onToggleComplete
        self.onSelect = onSelect
        self.onStartFocus = onStartFocus
        self.onMoveSection = onMoveSection
        self.onMoveToTomorrow = onMoveToTomorrow
        self.onReschedule = onReschedule
    }

    public var body: some View {
        let subtitle = rowSubtitle
        HStack(spacing: NebliiSpacing.sm) {
            Button(action: onSelect) {
                rowContent(subtitle: subtitle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(rowAccessibilityLabel(subtitle: subtitle))
            .accessibilityHint("Double tap to view task details")

            completionCheckbox
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 12)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(NebliiColor.divider.opacity(0.65), lineWidth: 1)
        )
        .opacity(task.isCompleted ? 0.62 : 1.0)
        .contextMenu {
            contextMenuItems
        }
    }

    @ViewBuilder
    private func rowContent(subtitle: String) -> some View {
        HStack(spacing: NebliiSpacing.sm) {
            if layoutMode == .list {
                NebliiIconBadge(icon: task.emoji, color: task.badgeColor, size: 42)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(task.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? NebliiColor.secondaryInk : NebliiColor.primaryInk)
                    .strikethrough(task.isCompleted, color: NebliiColor.secondaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                metadataLine(subtitle: subtitle)
            }

            Spacer(minLength: NebliiSpacing.xs)

            if layoutMode == .timeline {
                NebliiIconBadge(icon: task.emoji, color: task.badgeColor, size: 40)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func metadataLine(subtitle: String) -> some View {
        HStack(spacing: 6) {
            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(NebliiColor.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.85)

            if task.repeatRule != .none {
                Text("•")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NebliiColor.tertiaryInk)
                Image(systemName: "arrow.2.squarepath")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .accessibilityLabel("Repeats \(task.repeatRule.displayName)")
            }

            if !task.subtasks.isEmpty {
                Text("•")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NebliiColor.tertiaryInk)
                HStack(spacing: 3) {
                    Image(systemName: "checklist")
                        .font(.system(size: 10, weight: .semibold))
                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                }
                .foregroundStyle(NebliiColor.tertiaryInk)
                .fixedSize(horizontal: true, vertical: false)
            }
        }
    }

    private var rowSubtitle: String {
        if task.startTime != nil {
            return TodayReshuffleEngine.formatTimeRange(
                startTime: task.startTime,
                durationMinutes: task.durationMinutes,
                use24Hour: use24Hour
            )
        }
        return task.formattedDuration
    }

    private var completionCheckbox: some View {
        Button {
            if reduceMotion {
                onToggleComplete()
            } else {
                withAnimation(.snappy(duration: 0.22)) {
                    onToggleComplete()
                }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(task.isCompleted ? NebliiColor.warmCream : Color.clear)
                    .frame(width: 26, height: 26)
                    .overlay {
                        if !task.isCompleted {
                            Circle()
                                .strokeBorder(NebliiColor.warmCream.opacity(0.85), lineWidth: 1.8)
                        }
                    }

                if task.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(NebliiColor.invertedInk)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            task.isCompleted
                ? "Mark \(task.title) as incomplete"
                : "Mark \(task.title) as complete"
        )
        .accessibilityValue(task.isCompleted ? "Completed" : "Incomplete")
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(action: onToggleComplete) {
            Label(
                task.isCompleted ? "Undo" : "Complete",
                systemImage: task.isCompleted ? "arrow.uturn.backward" : "checkmark.circle"
            )
        }

        Button(action: onStartFocus) {
            Label("Start Focus", systemImage: "timer")
        }

        Button(action: onReschedule) {
            Label("Reschedule", systemImage: "calendar.badge.clock")
        }

        Button(action: onMoveToTomorrow) {
            Label("Move to Tomorrow", systemImage: "arrow.right.to.line")
        }

        Menu {
            ForEach(TimeOfDaySection.allCases.filter { $0 != task.section }) { section in
                Button {
                    onMoveSection(section)
                } label: {
                    Label(section.menuTitle, systemImage: section.systemImage)
                }
            }
        } label: {
            Label("Move Section", systemImage: "arrow.up.arrow.down")
        }

        Divider()

        Button(action: onToggleComplete) {
            Label(
                task.isCompleted ? "Mark Incomplete" : "Mark Complete",
                systemImage: task.isCompleted ? "circle" : "checkmark.circle"
            )
        }
    }

    private func rowAccessibilityLabel(subtitle: String) -> String {
        let status = task.isCompleted ? "Completed" : "Planned"
        return "\(task.title), \(subtitle), \(status)"
    }
}

/// Vertical free-time indicator rendered between time-of-day sections in Calendar Timeline mode.
public struct TodayTimelineGapRow: View {
    public let startLabel: String
    public let endLabel: String
    public let durationSummary: String
    public let onAddTask: () -> Void

    public init(
        startLabel: String,
        endLabel: String,
        durationSummary: String,
        onAddTask: @escaping () -> Void
    ) {
        self.startLabel = startLabel
        self.endLabel = endLabel
        self.durationSummary = durationSummary
        self.onAddTask = onAddTask
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(startLabel)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(NebliiColor.secondaryInk)

            HStack(alignment: .center, spacing: 0) {
                VStack(spacing: 10) {
                    ForEach(0..<4, id: \.self) { _ in
                        Circle()
                            .fill(NebliiColor.tertiaryInk.opacity(0.65))
                            .frame(width: 6, height: 6)
                    }
                }
                .frame(width: 22)
                .padding(.leading, 8)
                .accessibilityHidden(true)

                Text("\(durationSummary) → No plans")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .padding(.leading, 22)

                Spacer()

                Button(action: onAddTask) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(NebliiColor.invertedInk)
                        .frame(width: 28, height: 28)
                        .background(NebliiColor.warmCream, in: Circle())
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Add task between \(startLabel) and \(endLabel)")
            }

            Text(endLabel)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(NebliiColor.secondaryInk)
        }
        .padding(.vertical, 4)
    }
}
