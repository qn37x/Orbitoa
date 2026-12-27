import SwiftUI

/// Live preview card rendering Livii's Small Today Home Screen widget.
struct SmallTodayWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack {
                Text("Today")
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                Spacer()
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(LiviiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(LiviiColor.periwinkleAccent)
                    .padding(.horizontal, LiviiSpacing.xs)
                    .padding(.vertical, 3)
                    .background(LiviiColor.lavenderSurface, in: Capsule())
            }

            if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                HStack(spacing: LiviiSpacing.xs) {
                    LiviiIconBadge(
                        icon: nextTask.emoji,
                        color: badgeColor(for: nextTask.badgeColorHex),
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nextTask.title)
                            .font(LiviiTypography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(LiviiColor.primaryInk)
                            .lineLimit(2)
                        Text("\(nextTask.durationMinutes)m")
                            .font(LiviiTypography.caption)
                            .foregroundStyle(LiviiColor.secondaryInk)
                    }
                }
            }

            Spacer(minLength: 0)
            LiviiProgressTrack(progress: model.progressFraction)
        }
        .padding(LiviiSpacing.md)
        .frame(width: 176, height: 176, alignment: .topLeading)
        .liviiCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Small Today widget preview, \(model.completedCount) of \(model.totalCount) tasks complete"
        )
    }

    private func badgeColor(for hex: String) -> LiviiBadgeColor {
        LiviiBadgeColor.allCases.first(where: { $0.hexValue.caseInsensitiveCompare(hex) == .orderedSame })
            ?? .lavender
    }
}

/// Live preview card rendering Livii's Medium Timeline Home Screen widget.
struct MediumTimelineWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: LiviiSpacing.md) {
            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                Text("TODAY")
                    .font(LiviiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(LiviiColor.periwinkleAccent)

                Text("\(model.completedCount)/\(model.totalCount) done")
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text(model.focus.taskEmoji)
                        .font(.caption)
                    Text(LiviiFocusActivityFormatter.formattedRemaining(seconds: model.focus.remainingSeconds))
                        .font(LiviiTypography.caption)
                        .monospacedDigit()
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
                .padding(.horizontal, LiviiSpacing.xs)
                .padding(.vertical, 4)
                .background(LiviiColor.lavenderSurface, in: Capsule())
            }
            .frame(maxWidth: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                ForEach(model.tasks.prefix(3)) { task in
                    HStack(spacing: LiviiSpacing.xs) {
                        Text(task.emoji)
                            .font(.subheadline)
                        Text(task.title)
                            .font(LiviiTypography.caption)
                            .foregroundStyle(
                                task.isCompleted ? LiviiColor.tertiaryInk : LiviiColor.primaryInk
                            )
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .foregroundStyle(
                                task.isCompleted ? LiviiColor.success : LiviiColor.tertiaryInk
                            )
                    }
                }
            }
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: 340, minHeight: 164, alignment: .leading)
        .liviiCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Medium Timeline widget preview showing \(min(3, model.tasks.count)) tasks"
        )
    }
}

/// Live preview card rendering Livii's Lock Screen accessory widgets.
struct LockScreenWidgetPreviewCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: LiviiSpacing.md) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: model.progressFraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(LiviiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.white)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT IN LIVII")
                    .font(LiviiTypography.sectionPill)
                    .foregroundStyle(Color.white.opacity(0.75))
                if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                    Text("\(nextTask.emoji) \(nextTask.title)")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text("\(nextTask.durationMinutes) min block")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: 340)
        .background(lockScreenBackground)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Lock Screen circular and rectangular widget previews")
    }

    @ViewBuilder
    private var lockScreenBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        shape
            .fill(reduceTransparency ? LiviiColor.aiCanvas : LiviiColor.aiCanvas.opacity(0.92))
            .glassEffect(reduceTransparency ? .identity : .regular, in: shape)
    }
}

/// Live preview card rendering Livii's Focus Live Activity banner & Dynamic Island pill.
struct LiveActivityWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        let state = LiviiFocusActivityAttributes.ContentState.from(
            remainingSeconds: model.focus.remainingSeconds,
            totalSeconds: model.focus.totalSeconds,
            isRunning: model.focus.isRunning,
            soundscapeName: model.focus.soundscape.displayName
        )

        VStack(spacing: LiviiSpacing.sm) {
            HStack(spacing: LiviiSpacing.sm) {
                Text(model.focus.taskEmoji)
                    .font(.subheadline)
                Spacer()
                Text(state.formattedRemaining)
                    .font(LiviiTypography.caption)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundStyle(LiviiColor.periwinkleSoft)
            }
            .padding(.horizontal, LiviiSpacing.md)
            .frame(width: 196, height: 36)
            .background(Color.black, in: Capsule())

            VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
                HStack(spacing: LiviiSpacing.sm) {
                    LiviiOrbMascotView(mood: .idle, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.focus.taskTitle)
                            .font(LiviiTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text(state.soundscapeName)
                            .font(LiviiTypography.caption)
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    Spacer()
                    Text(state.formattedRemaining)
                        .font(LiviiTypography.editorialHeadline)
                        .monospacedDigit()
                        .foregroundStyle(LiviiColor.periwinkleSoft)
                }

                ProgressView(value: state.progressFraction)
                    .tint(LiviiColor.periwinkleAccent)
            }
            .padding(LiviiSpacing.md)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(LiviiColor.aiCanvas)
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Focus Live Activity preview for \(model.focus.taskTitle), \(state.formattedRemaining) remaining"
        )
    }
}
