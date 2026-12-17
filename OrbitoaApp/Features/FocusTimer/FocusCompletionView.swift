import SwiftUI

/// Warm celebratory summary presented after a focus session finishes or completes early.
public struct FocusCompletionView: View {
    public let record: FocusSessionRecord
    public let badgeColor: OrbitoaBadgeColor
    public let didUnlockDeepDiver: Bool
    public let onDone: () -> Void

    public init(
        record: FocusSessionRecord,
        badgeColor: OrbitoaBadgeColor = .cream,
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
            VStack(spacing: OrbitoaSpacing.lg) {
                OrbitoaOrbMascotView(mood: .happy, size: 84)
                    .padding(.top, OrbitoaSpacing.lg)

                VStack(spacing: OrbitoaSpacing.xs) {
                    Text("Beautiful focus")
                        .font(OrbitoaTypography.displayTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .multilineTextAlignment(.center)

                    Text("You stayed present with \(record.taskTitle).")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                summaryCard

                if didUnlockDeepDiver {
                    trophyBanner
                }
            }
            .padding(OrbitoaSpacing.xl)
            .frame(maxWidth: .infinity)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            OrbitoaPrimaryButton(
                title: "Done",
                trailingSystemImage: "checkmark",
                action: onDone
            )
            .padding(.horizontal, OrbitoaSpacing.xl)
            .padding(.vertical, OrbitoaSpacing.md)
            .background(OrbitoaColor.canvas)
        }
    }

    private var summaryCard: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaIconBadge(icon: record.taskEmoji, color: badgeColor, size: 48)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(record.taskTitle)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(focusedDurationText)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer()
            }

            Divider()
                .overlay(OrbitoaColor.divider)

            HStack(spacing: OrbitoaSpacing.sm) {
                Label(record.soundscape.displayName, systemImage: record.soundscape.systemImage)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                Spacer()

                Text("\(record.plannedMinutes) min plan")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
        .accessibilityElement(children: .combine)
    }

    private var trophyBanner: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Deep Diver Unlocked")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text(TrophyKind.deepDiver.subtitle)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer()
        }
        .padding(OrbitoaSpacing.md)
        .background(
            OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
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
