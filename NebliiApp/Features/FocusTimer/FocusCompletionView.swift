import SwiftUI

/// Warm celebratory summary presented after a focus session finishes or completes early.
public struct FocusCompletionView: View {
    public let record: FocusSessionRecord
    public let badgeColor: NebliiBadgeColor
    public let onDone: () -> Void

    public init(
        record: FocusSessionRecord,
        badgeColor: NebliiBadgeColor = .cream,
        onDone: @escaping () -> Void
    ) {
        self.record = record
        self.badgeColor = badgeColor
        self.onDone = onDone
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: NebliiSpacing.lg) {
                NebliiOrbMascotView(mood: .happy, size: 84)
                    .padding(.top, NebliiSpacing.lg)

                VStack(spacing: NebliiSpacing.xs) {
                    Text("Beautiful focus")
                        .font(NebliiTypography.displayTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                        .multilineTextAlignment(.center)

                    Text("You stayed present with \(record.taskTitle).")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                summaryCard
            }
            .padding(NebliiSpacing.xl)
            .frame(maxWidth: .infinity)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            NebliiPrimaryButton(
                title: "Done",
                trailingSystemImage: "checkmark",
                action: onDone
            )
            .padding(.horizontal, NebliiSpacing.xl)
            .padding(.vertical, NebliiSpacing.md)
            .background(NebliiColor.canvas)
        }
    }

    private var summaryCard: some View {
        VStack(spacing: NebliiSpacing.md) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiIconBadge(icon: record.taskEmoji, color: badgeColor, size: 48)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text(record.taskTitle)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(focusedDurationText)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer()
            }

            Divider()
                .overlay(NebliiColor.divider)

            HStack(spacing: NebliiSpacing.sm) {
                Label(record.soundscape.displayName, systemImage: record.soundscape.systemImage)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)

                Spacer()

                Text("\(record.plannedMinutes) min plan")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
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
