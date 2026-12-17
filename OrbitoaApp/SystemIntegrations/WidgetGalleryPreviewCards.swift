import SwiftUI

/// Live preview card rendering Yolloa's Small Today Home Screen widget.
struct SmallTodayWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("Today")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Spacer()
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .padding(.horizontal, YolloaSpacing.xs)
                    .padding(.vertical, 3)
                    .background(YolloaColor.lavenderSurface, in: Capsule())
            }

            if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                HStack(spacing: YolloaSpacing.xs) {
                    YolloaIconBadge(
                        icon: nextTask.emoji,
                        color: badgeColor(for: nextTask.badgeColorHex),
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nextTask.title)
                            .font(YolloaTypography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(YolloaColor.primaryInk)
                            .lineLimit(2)
                        Text("\(nextTask.durationMinutes)m")
                            .font(YolloaTypography.caption)
                            .foregroundStyle(YolloaColor.secondaryInk)
                    }
                }
            }

            Spacer(minLength: 0)
            YolloaProgressTrack(progress: model.progressFraction)
        }
        .padding(YolloaSpacing.md)
        .frame(width: 176, height: 176, alignment: .topLeading)
        .yolloaCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Small Today widget preview, \(model.completedCount) of \(model.totalCount) tasks complete"
        )
    }

    private func badgeColor(for hex: String) -> YolloaBadgeColor {
        YolloaBadgeColor.allCases.first(where: { $0.hexValue.caseInsensitiveCompare(hex) == .orderedSame })
            ?? .lavender
    }
}

/// Live preview card rendering Yolloa's Medium Timeline Home Screen widget.
struct MediumTimelineWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: YolloaSpacing.md) {
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("TODAY")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.periwinkleAccent)

                Text("\(model.completedCount)/\(model.totalCount) done")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text(model.focus.taskEmoji)
                        .font(.caption)
                    Text(YolloaFocusActivityFormatter.formattedRemaining(seconds: model.focus.remainingSeconds))
                        .font(YolloaTypography.caption)
                        .monospacedDigit()
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
                .padding(.horizontal, YolloaSpacing.xs)
                .padding(.vertical, 4)
                .background(YolloaColor.lavenderSurface, in: Capsule())
            }
            .frame(maxWidth: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                ForEach(model.tasks.prefix(3)) { task in
                    HStack(spacing: YolloaSpacing.xs) {
                        Text(task.emoji)
                            .font(.subheadline)
                        Text(task.title)
                            .font(YolloaTypography.caption)
                            .foregroundStyle(
                                task.isCompleted ? YolloaColor.tertiaryInk : YolloaColor.primaryInk
                            )
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .foregroundStyle(
                                task.isCompleted ? YolloaColor.success : YolloaColor.tertiaryInk
                            )
                    }
                }
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: 340, minHeight: 164, alignment: .leading)
        .yolloaCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Medium Timeline widget preview showing \(min(3, model.tasks.count)) tasks"
        )
    }
}

/// Live preview card rendering Yolloa's Lock Screen accessory widgets.
struct LockScreenWidgetPreviewCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: YolloaSpacing.md) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: model.progressFraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.white)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT IN YOLLOA")
                    .font(YolloaTypography.sectionPill)
                    .foregroundStyle(Color.white.opacity(0.75))
                if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                    Text("\(nextTask.emoji) \(nextTask.title)")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text("\(nextTask.durationMinutes) min block")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: 340)
        .background(lockScreenBackground)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Lock Screen circular and rectangular widget previews")
    }

    @ViewBuilder
    private var lockScreenBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if reduceTransparency {
            shape.fill(YolloaColor.aiCanvas)
        } else {
            shape
                .fill(YolloaColor.aiCanvas.opacity(0.92))
                .overlay(
                    shape.fill(.ultraThinMaterial).opacity(0.18)
                )
        }
    }
}

/// Live preview card rendering Yolloa's Focus Live Activity banner & Dynamic Island pill.
struct LiveActivityWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        let state = YolloaFocusActivityAttributes.ContentState.from(
            remainingSeconds: model.focus.remainingSeconds,
            totalSeconds: model.focus.totalSeconds,
            isRunning: model.focus.isRunning,
            soundscapeName: model.focus.soundscape.displayName
        )

        VStack(spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.sm) {
                Text(model.focus.taskEmoji)
                    .font(.subheadline)
                Spacer()
                Text(state.formattedRemaining)
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundStyle(YolloaColor.periwinkleSoft)
            }
            .padding(.horizontal, YolloaSpacing.md)
            .frame(width: 196, height: 36)
            .background(Color.black, in: Capsule())

            VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
                HStack(spacing: YolloaSpacing.sm) {
                    YolloaOrbMascotView(mood: .idle, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.focus.taskTitle)
                            .font(YolloaTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text(state.soundscapeName)
                            .font(YolloaTypography.caption)
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    Spacer()
                    Text(state.formattedRemaining)
                        .font(YolloaTypography.editorialHeadline)
                        .monospacedDigit()
                        .foregroundStyle(YolloaColor.periwinkleSoft)
                }

                ProgressView(value: state.progressFraction)
                    .tint(YolloaColor.periwinkleAccent)
            }
            .padding(YolloaSpacing.md)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(YolloaColor.aiCanvas)
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Focus Live Activity preview for \(model.focus.taskTitle), \(state.formattedRemaining) remaining"
        )
    }
}
