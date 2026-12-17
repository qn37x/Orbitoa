import SwiftUI

/// Elevated Yolloa task card row with icon badge, time range, completion toggle, and quick actions.
public struct TodayTaskRowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let task: YolloaTask
    public let use24Hour: Bool
    public let onToggleComplete: () -> Void
    public let onSelect: () -> Void
    public let onStartFocus: () -> Void
    public let onMoveSection: (TimeOfDaySection) -> Void
    public let onMoveToTomorrow: () -> Void
    public let onReschedule: () -> Void

    public init(
        task: YolloaTask,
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

    private var formattedTimeLabel: String {
        TodayReshuffleEngine.formatTimeRange(
            startTime: task.startTime,
            durationMinutes: task.durationMinutes,
            use24Hour: use24Hour
        )
    }

    public var body: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Button(action: onSelect) {
                rowContent
            }
            .buttonStyle(.plain)
            .accessibilityLabel(rowAccessibilityLabel)
            .accessibilityHint("Double tap to view task details")

            completionCheckbox
        }
        .padding(.horizontal, YolloaSpacing.md)
        .padding(.vertical, YolloaSpacing.sm)
        .yolloaCardStyle(cornerRadius: YolloaRadius.card)
        .opacity(task.isCompleted ? 0.62 : 1.0)
        .contextMenu {
            contextMenuItems
        }
    }

    private var rowContent: some View {
        HStack(spacing: YolloaSpacing.sm) {
            YolloaIconBadge(
                icon: task.emoji,
                color: task.badgeColor,
                size: 44
            )

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                HStack(spacing: YolloaSpacing.xs) {
                    Text(task.title)
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(task.isCompleted ? YolloaColor.secondaryInk : YolloaColor.primaryInk)
                        .strikethrough(task.isCompleted, color: YolloaColor.secondaryInk)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    if task.priority == .high && !task.isCompleted {
                        Circle()
                            .fill(YolloaColor.periwinkleAccent)
                            .frame(width: 7, height: 7)
                            .accessibilityLabel("High priority")
                    }
                }

                HStack(spacing: YolloaSpacing.xs) {
                    Text(formattedTimeLabel)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                        .lineLimit(1)

                    if !task.subtasks.isEmpty {
                        Label(
                            "\(task.completedSubtaskCount)/\(task.subtasks.count)",
                            systemImage: "checklist"
                        )
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.tertiaryInk)
                    }
                }
            }

            Spacer(minLength: YolloaSpacing.xs)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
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
                    .fill(task.isCompleted ? YolloaColor.periwinkleAccent : Color.clear)
                    .frame(width: 26, height: 26)
                    .overlay {
                        if !task.isCompleted {
                            Circle()
                                .strokeBorder(YolloaColor.tertiaryInk.opacity(0.65), lineWidth: 2)
                        }
                    }

                if task.isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(YolloaColor.invertedInk)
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

    private var rowAccessibilityLabel: String {
        let status = task.isCompleted ? "Completed" : "Planned"
        return "\(task.title), \(formattedTimeLabel), \(status)"
    }
}
