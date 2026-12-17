import SwiftUI

/// Live preview card rendering Orbitoa's Small Today Home Screen widget.
struct SmallTodayWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("Today")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Spacer()
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .padding(.horizontal, OrbitoaSpacing.xs)
                    .padding(.vertical, 3)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }

            if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                HStack(spacing: OrbitoaSpacing.xs) {
                    OrbitoaIconBadge(
                        icon: nextTask.emoji,
                        color: badgeColor(for: nextTask.badgeColorHex),
                        size: 32
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nextTask.title)
                            .font(OrbitoaTypography.caption)
                            .fontWeight(.semibold)
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .lineLimit(2)
                        Text("\(nextTask.durationMinutes)m")
                            .font(OrbitoaTypography.caption)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                    }
                }
            }

            Spacer(minLength: 0)
            OrbitoaProgressTrack(progress: model.progressFraction)
        }
        .padding(OrbitoaSpacing.md)
        .frame(width: 176, height: 176, alignment: .topLeading)
        .orbitoaCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Small Today widget preview, \(model.completedCount) of \(model.totalCount) tasks complete"
        )
    }

    private func badgeColor(for hex: String) -> OrbitoaBadgeColor {
        OrbitoaBadgeColor.allCases.first(where: { $0.hexValue.caseInsensitiveCompare(hex) == .orderedSame })
            ?? .lavender
    }
}

/// Live preview card rendering Orbitoa's Medium Timeline Home Screen widget.
struct MediumTimelineWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: OrbitoaSpacing.md) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("TODAY")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)

                Text("\(model.completedCount)/\(model.totalCount) done")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer(minLength: 0)

                HStack(spacing: 6) {
                    Text(model.focus.taskEmoji)
                        .font(.caption)
                    Text(OrbitoaFocusActivityFormatter.formattedRemaining(seconds: model.focus.remainingSeconds))
                        .font(OrbitoaTypography.caption)
                        .monospacedDigit()
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
                .padding(.horizontal, OrbitoaSpacing.xs)
                .padding(.vertical, 4)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }
            .frame(maxWidth: 112, alignment: .leading)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                ForEach(model.tasks.prefix(3)) { task in
                    HStack(spacing: OrbitoaSpacing.xs) {
                        Text(task.emoji)
                            .font(.subheadline)
                        Text(task.title)
                            .font(OrbitoaTypography.caption)
                            .foregroundStyle(
                                task.isCompleted ? OrbitoaColor.tertiaryInk : OrbitoaColor.primaryInk
                            )
                            .strikethrough(task.isCompleted)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .foregroundStyle(
                                task.isCompleted ? OrbitoaColor.success : OrbitoaColor.tertiaryInk
                            )
                    }
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: 340, minHeight: 164, alignment: .leading)
        .orbitoaCardStyle(cornerRadius: 24)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Medium Timeline widget preview showing \(min(3, model.tasks.count)) tasks"
        )
    }
}

/// Live preview card rendering Orbitoa's Lock Screen accessory widgets.
struct LockScreenWidgetPreviewCard: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let model: WidgetGallerySnapshotModel

    var body: some View {
        HStack(spacing: OrbitoaSpacing.md) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.25), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: model.progressFraction)
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Text("\(model.completedCount)/\(model.totalCount)")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(Color.white)
            }
            .frame(width: 56, height: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text("NEXT IN ORBITOA")
                    .font(OrbitoaTypography.sectionPill)
                    .foregroundStyle(Color.white.opacity(0.75))
                if let nextTask = model.nextIncompleteTask ?? model.tasks.first {
                    Text("\(nextTask.emoji) \(nextTask.title)")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text("\(nextTask.durationMinutes) min block")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.8))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: 340)
        .background(lockScreenBackground)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Lock Screen circular and rectangular widget previews")
    }

    @ViewBuilder
    private var lockScreenBackground: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        if reduceTransparency {
            shape.fill(OrbitoaColor.aiCanvas)
        } else {
            shape
                .fill(OrbitoaColor.aiCanvas.opacity(0.92))
                .overlay(
                    shape.fill(.ultraThinMaterial).opacity(0.18)
                )
        }
    }
}

/// Live preview card rendering Orbitoa's Focus Live Activity banner & Dynamic Island pill.
struct LiveActivityWidgetPreviewCard: View {
    let model: WidgetGallerySnapshotModel

    var body: some View {
        let state = OrbitoaFocusActivityAttributes.ContentState.from(
            remainingSeconds: model.focus.remainingSeconds,
            totalSeconds: model.focus.totalSeconds,
            isRunning: model.focus.isRunning,
            soundscapeName: model.focus.soundscape.displayName
        )

        VStack(spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Text(model.focus.taskEmoji)
                    .font(.subheadline)
                Spacer()
                Text(state.formattedRemaining)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .monospacedDigit()
                    .foregroundStyle(OrbitoaColor.periwinkleSoft)
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .frame(width: 196, height: 36)
            .background(Color.black, in: Capsule())

            VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
                HStack(spacing: OrbitoaSpacing.sm) {
                    OrbitoaOrbMascotView(mood: .idle, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.focus.taskTitle)
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text(state.soundscapeName)
                            .font(OrbitoaTypography.caption)
                            .foregroundStyle(Color.white.opacity(0.78))
                    }
                    Spacer()
                    Text(state.formattedRemaining)
                        .font(OrbitoaTypography.editorialHeadline)
                        .monospacedDigit()
                        .foregroundStyle(OrbitoaColor.periwinkleSoft)
                }

                ProgressView(value: state.progressFraction)
                    .tint(OrbitoaColor.periwinkleAccent)
            }
            .padding(OrbitoaSpacing.md)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(OrbitoaColor.aiCanvas)
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Focus Live Activity preview for \(model.focus.taskTitle), \(state.formattedRemaining) remaining"
        )
    }
}
