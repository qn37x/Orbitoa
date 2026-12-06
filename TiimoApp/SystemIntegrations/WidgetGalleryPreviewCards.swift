import SwiftUI

/// Live preview card rendering Tiimo's Small Today Home Screen widget.
struct SmallTodayWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                Text("Today")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Spacer()
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .padding(.horizontal, TiimoSpacing.xs)
                    .padding(.vertical, 3)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
            }

            if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                HStack(spacing: TiimoSpacing.xs) {
                    TiimoIconBadge(
                        icon: nextTask.emoji,
                        color: badgeColor(for: nextTask.badgeColorHex),
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nextTask.title)
                            .font(TiimoTypography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(TiimoColor.primaryInk)
                            .lineLimit(2)
                        Text("\(nextTask.durationMinutes)m")
                            .font(TiimoTypography.caption)
                            .foregroundStyle(TiimoColor.secondaryInk)
                    }
                }
            }

            Spacer(minLength: 0)
            TiimoProgressTrack(progress: model.progressFraction)
        }
        .padding(TiimoSpacing.md)
        .frame(width: 176, height: 176, alignment: .topLeading)
        .tiimoCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Small Today widget preview, \(model.completedCount) of \(model.totalCount) tasks complete"
        )
    }

    private func badgeColor(for hex: String) -> TiimoBadgeColor {
        TiimoBadgeColor.allCases.first(where: { $0.hexValue.caseInsensitiveCompare(hex) == .orderedSame })
            ?? .lavender
    }
}

/// Live preview card rendering Tiimo's Medium Timeline Home Screen widget.
struct MediumTimelineWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: TiimoSpacing.md) {
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                Text("TODAY")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.periwinkleAccent)

                Text("\(model.completedCount)/\(model.totalCount) done")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text(model.focus.taskEmoji)
                        .font(.caption)
                    Text(TiimoFocusActivityFormatter.formattedRemaining(seconds: model.focus.remainingSeconds))
                        .font(TiimoTypography.caption)
                        .monospacedDigit()
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
                .padding(.horizontal, TiimoSpacing.xs)
                .padding(.vertical, 4)
                .background(TiimoColor.lavenderSurface, in: Capsule())
            }
            .frame(maxWidth: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                ForEach(model.tasks.prefix(3)) { task in
                    HStack(spacing: TiimoSpacing.xs) {
                        Text(task.emoji)
                            .font(.subheadline)
                        Text(task.title)
                            .font(TiimoTypography.caption)
                            .foregroundStyle(
                                task.isCompleted ? TiimoColor.tertiaryInk : TiimoColor.primaryInk
                            )
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .foregroundStyle(
                                task.isCompleted ? TiimoColor.success : TiimoWidgetPaletteFallback.iconTint
                            )
                    }
                }
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: 340, minHeight: 164, alignment: .leading)
        .tiimoCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Medium Timeline widget preview showing \(min(3, model.tasks.count)) tasks"
        )
    }
}

/// Live preview card rendering Tiimo's Lock Screen accessory widgets.
struct LockScreenWidgetPreviewCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: TiimoSpacing.md) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: model.progressFraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.white)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT IN TIIMO")
                    .font(TiimoTypography.sectionPill)
                    .foregroundStyle(Color.white.opacity(0.75))
                if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                    Text("\(nextTask.emoji) \(nextTask.title)")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text("\(nextTask.durationMinutes) min block")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: 340)
        .background(lockScreenBackground)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Lock Screen circular and rectangular widget previews")
    }

    @ViewBuilder
    private var lockScreenBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if reduceTransparency {
            shape.fill(TiimoColor.aiCanvas)
        } else {
            shape
                .fill(TiimoColor.aiCanvas.opacity(0.92))
                .overlay(
                    shape.fill(.ultraThinMaterial).opacity(0.18)
                )
        }
    }
}

/// Live preview card rendering Tiimo's Focus Live Activity banner & Dynamic Island pill.
struct LiveActivityWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        let state = TiimoFocusActivityAttributes.ContentState.from(
            remainingSeconds: model.focus.remainingSeconds,
            totalSeconds: model.focus.totalSeconds,
            isRunning: model.focus.isRunning,
            soundscapeName: model.focus.soundscape.displayName
        )

        VStack(spacing: TiimoSpacing.sm) {
            HStack(spacing: TiimoSpacing.sm) {
                Text(model.focus.taskEmoji)
                    .font(.subheadline)
                Spacer()
                Text(state.formattedRemaining)
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundStyle(TiimoColor.periwinkleSoft)
            }
            .padding(.horizontal, TiimoSpacing.md)
            .frame(width: 196, height: 36)
            .background(Color.black, in: Capsule())

            VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
                HStack(spacing: TiimoSpacing.sm) {
                    TiimoOrbMascotView(mood: .idle, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.focus.taskTitle)
                            .font(TiimoTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text(state.soundscapeName)
                            .font(TiimoTypography.caption)
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    Spacer()
                    Text(state.formattedRemaining)
                        .font(TiimoTypography.editorialHeadline)
                        .monospacedDigit()
                        .foregroundStyle(TiimoColor.periwinkleSoft)
                }

                ProgressView(value: state.progressFraction)
                    .tint(TiimoColor.periwinkleAccent)
            }
            .padding(TiimoSpacing.md)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(TiimoColor.aiCanvas)
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Focus Live Activity preview for \(model.focus.taskTitle), \(state.formattedRemaining) remaining"
        )
    }
}
