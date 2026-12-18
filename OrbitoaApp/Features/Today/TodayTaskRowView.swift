import SwiftUI

/// Elevated OLED Orbitoa task card row with icon badge, non-truncating time range, completion toggle, and quick actions.
public struct TodayTaskRowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let task: OrbitoaTask
    public let use24Hour: Bool
    public let onToggleComplete: () -> Void
    public let onSelect: () -> Void
    public let onStartFocus: () -> Void
    public let onMoveSection: (TimeOfDaySection) -> Void
    public let onMoveToTomorrow: () -> Void
    public let onReschedule: () -> Void

    public init(
        task: OrbitoaTask,
        use24Hour: Bool = false,
        onToggleComplete: @escaping () -> Void,
        onSelect: @escaping () -> Void,
        onStartFocus: @escaping () -> Void = {},
        onMoveSection: @escaping (TimeOfDaySection) -> Void = { _ in },
        onMoveToTomorrow: @escaping () -> Void = {},
        onReschedule: @escaping () -> Void = {}
    ) {
        self.task = task
        self.use24Hour = use24Hour
        self.onToggleComplete = onToggleComplete
        self.onSelect = onSelect
        self.onStartFocus = onStartFocus
        self.onMoveSection = onMoveSection
        self.onMoveToTomorrow = onMoveToTomorrow
        self.onReschedule = onReschedule
    }

    public var body: some View {
        let timeLabel = TodayReshuffleEngine.formatTimeRange(
            startTime: task.startTime,
            durationMinutes: task.durationMinutes,
            use24Hour: use24Hour
        )
        HStack(spacing: OrbitoaSpacing.sm) {
            Button(action: onSelect) {
                rowContent(timeLabel: timeLabel)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(rowAccessibilityLabel(timeLabel: timeLabel))
            .accessibilityHint("Double tap to view task details")

            completionCheckbox
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, OrbitoaSpacing.sm)
        .orbitoaCardStyle(cornerRadius: OrbitoaRadius.md)
        .opacity(task.isCompleted ? 0.62 : 1.0)
        .contextMenu {
            contextMenuItems
        }
    }

    private func rowContent(timeLabel: String) -> some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(
                icon: task.emoji,
                color: task.badgeColor,
                size: 42
            )

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Text(task.title)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(task.isCompleted ? OrbitoaColor.secondaryInk : OrbitoaColor.primaryInk)
                        .strikethrough(task.isCompleted, color: OrbitoaColor.secondaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if task.priority == .high && !task.isCompleted {
                        Circle()
                            .fill(OrbitoaColor.warmCream)
                            .frame(width: 6, height: 6)
                            .accessibilityLabel("High priority")
                    }
                }

                timeAndSubtasksMetadata(timeLabel: timeLabel)
            }

            Spacer(minLength: OrbitoaSpacing.xxs)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func timeAndSubtasksMetadata(timeLabel: String) -> some View {
        if task.subtasks.isEmpty {
            Text(timeLabel)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } else {
            VStack(alignment: .leading, spacing: 3) {
                Text(timeLabel)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                HStack(spacing: 4) {
                    Image(systemName: "checklist")
                        .font(.caption2.weight(.semibold))
                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                        .font(OrbitoaTypography.caption.weight(.semibold))
                        .monospacedDigit()
                }
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .fixedSize(horizontal: true, vertical: false)
            }
        }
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
                    .fill(task.isCompleted ? OrbitoaColor.warmCream : Color.clear)
                    .frame(width: 26, height: 26)
                    .overlay {
                        if !task.isCompleted {
                            Circle()
                                .strokeBorder(OrbitoaColor.tertiaryInk.opacity(0.75), lineWidth: 1.75)
                        }
                    }

                if task.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(OrbitoaColor.invertedInk)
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
        Button {
            onStartFocus()
        } label: {
            Label("Start Focus", systemImage: "timer")
        }

        Button {
            onReschedule()
        } label: {
            Label("Reschedule", systemImage: "calendar.badge.clock")
        }

        Button {
            onMoveToTomorrow()
        } label: {
            Label("Move to Tomorrow", systemImage: "arrow.right.to.line")
        }

        Menu {
            ForEach(TimeOfDaySection.allCases.filter { $0 != task.section }) { section in
                Button {
                    onMoveSection(section)
                } label: {
                    Label(section.displayTitle.capitalized, systemImage: section.systemImage)
                }
            }
        } label: {
            Label("Move Section", systemImage: "arrow.up.arrow.down")
        }

        Divider()

        Button {
            onToggleComplete()
        } label: {
            Label(
                task.isCompleted ? "Mark Incomplete" : "Mark Complete",
                systemImage: task.isCompleted ? "circle" : "checkmark.circle"
            )
        }
    }

    private func rowAccessibilityLabel(timeLabel: String) -> String {
        let status = task.isCompleted ? "Completed" : "Planned"
        return "\(task.title), \(timeLabel), \(status)"
    }
}