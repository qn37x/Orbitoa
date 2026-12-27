import SwiftUI

/// Warm celebratory summary presented after a focus session finishes or completes early.
public struct FocusCompletionView: View {
    public let record: FocusSessionRecord
    public let badgeColor: LiviiBadgeColor
    public let onDone: () -> Void

    public init(
        record: FocusSessionRecord,
        badgeColor: LiviiBadgeColor = .cream,
        onDone: @escaping () -> Void
    ) {
        self.record = record
        self.badgeColor = badgeColor
        self.onDone = onDone
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: LiviiSpacing.lg) {
                LiviiOrbMascotView(mood: .happy, size: 84)
                    .padding(.top, LiviiSpacing.lg)

                VStack(spacing: LiviiSpacing.xs) {
                    Text("Beautiful focus")
                        .font(LiviiTypography.displayTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                        .multilineTextAlignment(.center)

                    Text("You stayed present with \(record.taskTitle).")
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                summaryCard
            }
            .padding(LiviiSpacing.xl)
            .frame(maxWidth: .infinity)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            LiviiPrimaryButton(
                title: "Done",
                trailingSystemImage: "checkmark",
                action: onDone
            )
            .padding(.horizontal, LiviiSpacing.xl)
            .padding(.vertical, LiviiSpacing.md)
            .background(LiviiColor.canvas)
        }
    }

    private var summaryCard: some View {
        VStack(spacing: LiviiSpacing.md) {
            HStack(spacing: LiviiSpacing.md) {
                LiviiIconBadge(icon: record.taskEmoji, color: badgeColor, size: 48)

                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text(record.taskTitle)
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)

                    Text(focusedDurationText)
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }

                Spacer()
            }

            Divider()
                .overlay(LiviiColor.divider)

            HStack(spacing: LiviiSpacing.sm) {
                Label(record.soundscape.displayName, systemImage: record.soundscape.systemImage)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)

                Spacer()

                Text("\(record.plannedMinutes) min plan")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
        .accessibilityElement(children: .combine)
    }

    private var focusedDurationText: String {
        let totalSeconds = max(0, record.elapsedSeconds)
        if totalSeconds < 60 {
            return "Focused for \(totalSeconds)s"
        }
        let minutes = totalSeconds / 60
        let remainingSeconds = totalSeconds % 60
        if remainingSeconds == 0 {
            return "Focused for \(minutes) min"
        }
        return "Focused for \(minutes)m \(remainingSeconds)s"
    }
}
