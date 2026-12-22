import SwiftUI

/// Live preview card rendering Neblii's Small Today Home Screen widget.
struct SmallTodayWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack {
                Text("Today")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(NebliiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(NebliiColor.periwinkleAccent)
                    .padding(.horizontal, NebliiSpacing.xs)
                    .padding(.vertical, 3)
                    .background(NebliiColor.lavenderSurface, in: Capsule())
            }

            if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                HStack(spacing: NebliiSpacing.xs) {
                    NebliiIconBadge(
                        icon: nextTask.emoji,
                        color: badgeColor(for: nextTask.badgeColorHex),
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nextTask.title)
                            .font(NebliiTypography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(NebliiColor.primaryInk)
                            .lineLimit(2)
                        Text("\(nextTask.durationMinutes)m")
                            .font(NebliiTypography.caption)
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }
                }
            }

            Spacer(minLength: 0)
            NebliiProgressTrack(progress: model.progressFraction)
        }
        .padding(NebliiSpacing.md)
        .frame(width: 176, height: 176, alignment: .topLeading)
        .nebliiCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Small Today widget preview, \(model.completedCount) of \(model.totalCount) tasks complete"
        )
    }

    private func badgeColor(for hex: String) -> NebliiBadgeColor {
        NebliiBadgeColor.allCases.first(where: { $0.hexValue.caseInsensitiveCompare(hex) == .orderedSame })
            ?? .lavender
    }
}

/// Live preview card rendering Neblii's Medium Timeline Home Screen widget.
struct MediumTimelineWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: NebliiSpacing.md) {
            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("TODAY")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.periwinkleAccent)

                Text("\(model.completedCount)/\(model.totalCount) done")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text(model.focus.taskEmoji)
                        .font(.caption)
                    Text(NebliiFocusActivityFormatter.formattedRemaining(seconds: model.focus.remainingSeconds))
                        .font(NebliiTypography.caption)
                        .monospacedDigit()
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
                .padding(.horizontal, NebliiSpacing.xs)
                .padding(.vertical, 4)
                .background(NebliiColor.lavenderSurface, in: Capsule())
            }
            .frame(maxWidth: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                ForEach(model.tasks.prefix(3)) { task in
                    HStack(spacing: NebliiSpacing.xs) {
                        Text(task.emoji)
                            .font(.subheadline)
                        Text(task.title)
                            .font(NebliiTypography.caption)
                            .foregroundStyle(
                                task.isCompleted ? NebliiColor.tertiaryInk : NebliiColor.primaryInk
                            )
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .foregroundStyle(
                                task.isCompleted ? NebliiColor.success : NebliiColor.tertiaryInk
                            )
                    }
                }
            }
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: 340, minHeight: 164, alignment: .leading)
        .nebliiCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Medium Timeline widget preview showing \(min(3, model.tasks.count)) tasks"
        )
    }
}

/// Live preview card rendering Neblii's Lock Screen accessory widgets.
struct LockScreenWidgetPreviewCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: NebliiSpacing.md) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: model.progressFraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(NebliiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.white)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT IN NEBLII")
                    .font(NebliiTypography.sectionPill)
                    .foregroundStyle(Color.white.opacity(0.75))
                if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                    Text("\(nextTask.emoji) \(nextTask.title)")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text("\(nextTask.durationMinutes) min block")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: 340)
        .background(lockScreenBackground)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Lock Screen circular and rectangular widget previews")
    }

    @ViewBuilder
    private var lockScreenBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if reduceTransparency {
            shape.fill(NebliiColor.aiCanvas)
        } else {
            shape
                .fill(NebliiColor.aiCanvas.opacity(0.92))
                .overlay(
                    shape.fill(.ultraThinMaterial).opacity(0.18)
                )
        }
    }
}

/// Live preview card rendering Neblii's Focus Live Activity banner & Dynamic Island pill.
struct LiveActivityWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        let state = NebliiFocusActivityAttributes.ContentState.from(
            remainingSeconds: model.focus.remainingSeconds,
            totalSeconds: model.focus.totalSeconds,
            isRunning: model.focus.isRunning,
            soundscapeName: model.focus.soundscape.displayName
        )

        VStack(spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                Text(model.focus.taskEmoji)
                    .font(.subheadline)
                Spacer()
                Text(state.formattedRemaining)
                    .font(NebliiTypography.caption)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundStyle(NebliiColor.periwinkleSoft)
            }
            .padding(.horizontal, NebliiSpacing.md)
            .frame(width: 196, height: 36)
            .background(Color.black, in: Capsule())

            VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
                HStack(spacing: NebliiSpacing.sm) {
                    NebliiOrbMascotView(mood: .idle, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.focus.taskTitle)
                            .font(NebliiTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text(state.soundscapeName)
                            .font(NebliiTypography.caption)
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    Spacer()
                    Text(state.formattedRemaining)
                        .font(NebliiTypography.editorialHeadline)
                        .monospacedDigit()
                        .foregroundStyle(NebliiColor.periwinkleSoft)
                }

                ProgressView(value: state.progressFraction)
                    .tint(NebliiColor.periwinkleAccent)
            }
            .padding(NebliiSpacing.md)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(NebliiColor.aiCanvas)
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Focus Live Activity preview for \(model.focus.taskTitle), \(state.formattedRemaining) remaining"
        )
    }
}
