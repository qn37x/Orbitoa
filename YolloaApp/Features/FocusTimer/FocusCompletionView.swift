import SwiftUI

/// Warm celebratory summary presented after a focus session finishes or completes early.
public struct FocusCompletionView: View {
    public let record: FocusSessionRecord
    public let badgeColor: YolloaBadgeColor
    public let didUnlockDeepDiver: Bool
    public let onDone: () -> Void

    public init(
        record: FocusSessionRecord,
        badgeColor: YolloaBadgeColor = .cream,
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
            VStack(spacing: YolloaSpacing.lg) {
                YolloaOrbMascotView(mood: .happy, size: 84)
                    .padding(.top, YolloaSpacing.lg)

                VStack(spacing: YolloaSpacing.xs) {
                    Text("Beautiful focus")
                        .font(YolloaTypography.displayTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                        .multilineTextAlignment(.center)

                    Text("You stayed present with \(record.taskTitle).")
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                        .multilineTextAlignment(.center)
                }

                summaryCard

                if didUnlockDeepDiver {
                    trophyBanner
                }
            }
            .padding(YolloaSpacing.xl)
            .frame(maxWidth: .infinity)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            YolloaPrimaryButton(
                title: "Done",
                trailingSystemImage: "checkmark",
                action: onDone
            )
            .padding(.horizontal, YolloaSpacing.xl)
            .padding(.vertical, YolloaSpacing.md)
            .background(YolloaColor.canvas)
        }
    }

    private var summaryCard: some View {
        VStack(spacing: YolloaSpacing.md) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaIconBadge(icon: record.taskEmoji, color: badgeColor, size: 48)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text(record.taskTitle)
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text(focusedDurationText)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                Spacer()
            }

            Divider()
                .overlay(YolloaColor.divider)

            HStack(spacing: YolloaSpacing.sm) {
                Label(record.soundscape.displayName, systemImage: record.soundscape.systemImage)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)

                Spacer()

                Text("\(record.plannedMinutes) min plan")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
        .accessibilityElement(children: .combine)
    }

    private var trophyBanner: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(YolloaColor.periwinkleAccent)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Deep Diver Unlocked")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text(TrophyKind.deepDiver.subtitle)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer()
        }
        .padding(YolloaSpacing.md)
        .background(
            YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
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
