import SwiftUI

/// Warm celebratory summary presented after a focus session finishes or completes early.
public struct FocusCompletionView: View {
    public let record: FocusSessionRecord
    public let badgeColor: TiimoBadgeColor
    public let didUnlockDeepDiver: Bool
    public let onDone: () -> Void

    public init(
        record: FocusSessionRecord,
        badgeColor: TiimoBadgeColor = .cream,
        didUnlockDeepDiver: Bool = false,
        onDone: @escaping () -> Void
    ) {
        self.record = record
        self.badgeColor = badgeColor
        self.didUnlockDeepDiver = didUnlockDeepDiver
        self.onDone = onDone
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: TiimoSpacing.lg) {
                TiimoOrbMascotView(mood: .happy, size: 84)
                    .padding(.top, TiimoSpacing.lg)

                VStack(spacing: TiimoSpacing.xs) {
                    Text("Beautiful focus")
                        .font(TiimoTypography.displayTitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                        .multilineTextAlignment(.center)

                    Text("You stayed present with \(record.taskTitle).")
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                summaryCard

                if didUnlockDeepDiver {
                    trophyBanner
                }
            }
            .padding(TiimoSpacing.xl)
            .frame(maxWidth: .infinity)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TiimoPrimaryButton(
                title: "Done",
                trailingSystemImage: "checkmark",
                action: onDone
            )
            .padding(.horizontal, TiimoSpacing.xl)
            .padding(.vertical, TiimoSpacing.md)
            .background(TiimoColor.canvas)
        }
    }

    private var summaryCard: some View {
        VStack(spacing: TiimoSpacing.md) {
            HStack(spacing: TiimoSpacing.md) {
                TiimoIconBadge(icon: record.taskEmoji, color: badgeColor, size: 48)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text(record.taskTitle)
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text(focusedDurationText)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                Spacer()
            }

            Divider()
                .overlay(TiimoColor.divider)

            HStack(spacing: TiimoSpacing.sm) {
                Label(record.soundscape.displayName, systemImage: record.soundscape.systemImage)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)

                Spacer()

                Text("\(record.plannedMinutes) min plan")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
        .accessibilityElement(children: .combine)
    }

    private var trophyBanner: some View {
        HStack(spacing: TiimoSpacing.sm) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(TiimoColor.periwinkleAccent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Deep Diver Unlocked")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text(TrophyKind.deepDiver.subtitle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer()
        }
        .padding(TiimoSpacing.md)
        .background(
            TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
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
