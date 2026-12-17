import SwiftUI

/// Step 1: Editorial welcome surface introducing Yolloa's calm planning philosophy.
struct OnboardingWelcomeStepView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
            HStack {
                Spacer()
                YolloaOrbMascotView(mood: .waving, size: 96)
                Spacer()
            }
            .padding(.vertical, YolloaSpacing.sm)

            VStack(spacing: YolloaSpacing.sm) {
                highlightRow(
                    emoji: "🗓️",
                    color: .lavender,
                    title: "Visual day timeline",
                    detail: "See morning, day, and evening anchors without calendar clutter."
                )
                highlightRow(
                    emoji: "⏱️",
                    color: .sky,
                    title: "Gentle focus timers",
                    detail: "Stay anchored with soothing soundscapes and soft progress rings."
                )
                highlightRow(
                    emoji: "✨",
                    color: .mint,
                    title: "Zero-guilt routines",
                    detail: "Flexible lists and small wins that adapt to your energy."
                )
            }
        }
    }

    private func highlightRow(
        emoji: String,
        color: YolloaBadgeColor,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: YolloaSpacing.md) {
            YolloaIconBadge(icon: emoji, color: color, size: 44)

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text(title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Text(detail)
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Step 2: Planning style picker backed by `PlanningStyle`.
struct OnboardingPlanningStyleStepView: View {
    @Binding var selectedStyle: PlanningStyle

    var body: some View {
        VStack(spacing: YolloaSpacing.sm) {
            ForEach(PlanningStyle.allCases) { style in
                let isSelected = selectedStyle == style
                Button {
                    selectedStyle = style
                } label: {
                    HStack(spacing: YolloaSpacing.md) {
                        YolloaIconBadge(
                            icon: style.emoji,
                            color: isSelected ? .lavender : .cream,
                            size: 46
                        )

                        VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                            Text(style.title)
                                .font(YolloaTypography.cardTitle)
                                .foregroundStyle(YolloaColor.primaryInk)
                            Text(style.subtitle)
                                .font(YolloaTypography.cardSubtitle)
                                .foregroundStyle(YolloaColor.secondaryInk)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: YolloaSpacing.xs)

                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(
                                isSelected ? YolloaColor.periwinkleAccent : YolloaColor.tertiaryInk
                            )
                            .accessibilityHidden(true)
                    }
                    .padding(YolloaSpacing.md)
                    .frame(minHeight: 68)
                    .background(
                        isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                            .strokeBorder(
                                isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(style.title), \(style.subtitle)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

/// Step 3: Daytime routine chip picker with "✨ Suggest for me" helper.
struct OnboardingRoutinePickerStepView: View {
    let chips: [OnboardingRoutineChip]
    let selectedIDs: Set<String>
    let onSuggest: () -> Void
    let onToggle: (OnboardingRoutineChip) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: YolloaSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack {
                YolloaSecondaryButton(
                    title: "✨ Suggest for me",
                    action: onSuggest
                )
                .accessibilityHint("Selects a balanced set of morning, day, and evening anchors")

                Spacer()

                Text("\(selectedIDs.count) chosen")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .accessibilityLabel("\(selectedIDs.count) routines selected")
            }

            LazyVGrid(columns: columns, spacing: YolloaSpacing.sm) {
                ForEach(chips) { chip in
                    chipButton(for: chip)
                }
            }
        }
    }

    private func chipButton(for chip: OnboardingRoutineChip) -> some View {
        let isSelected = selectedIDs.contains(chip.id)
        return Button {
            onToggle(chip)
        } label: {
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                HStack(spacing: YolloaSpacing.xs) {
                    YolloaIconBadge(icon: chip.emoji, color: chip.badgeColor, size: 34)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(
                            isSelected ? YolloaColor.periwinkleAccent : YolloaColor.tertiaryInk
                        )
                        .accessibilityHidden(true)
                }

                Text(chip.title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(chip.section.displayTitle) • \(chip.durationMinutes)m")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
            .padding(YolloaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .background(
                isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(chip.title), \(chip.section.displayTitle), \(chip.durationMinutes) minutes")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Step 4: Notification permission step with lock-screen preview card.
struct OnboardingNotificationStepView: View {
    let status: OnboardingNotificationStatus
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
            VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
                HStack(spacing: YolloaSpacing.sm) {
                    YolloaIconBadge(icon: "🥗", color: .sage, size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Yolloa")
                            .font(YolloaTypography.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(YolloaColor.secondaryInk)
                        Text("Lunch starts in 10 min.")
                            .font(YolloaTypography.cardTitle)
                            .foregroundStyle(YolloaColor.primaryInk)
                    }

                    Spacer()

                    Text("now")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.tertiaryInk)
                }

                Text("Time to save your notes and ease into a nourishing midday break.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
            .padding(YolloaSpacing.md)
            .yolloaGlassSurface()
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Notification preview: Lunch starts in 10 minutes")

            if status == .authorized {
                Label("Notifications enabled", systemImage: "checkmark.circle.fill")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.success)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
    }
}

/// Step 5: Mascot transition and SlideToUnlockBar for unlocking First Spark (Ignition).
struct OnboardingStreakUnlockStepView: View {
    let hasUnlocked: Bool
    let onUnlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(mood: hasUnlocked ? .happy : .waving, size: 76)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text(hasUnlocked ? "First Spark unlocked!" : "Ready when you are")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                    Text(
                        hasUnlocked
                            ? "Your streak has started—day 1 is lit."
                            : "Slide the purple pill below to earn your Ignition trophy."
                    )
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                }
            }
            .padding(YolloaSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .yolloaCardStyle()

            HStack(spacing: YolloaSpacing.md) {
                YolloaIconBadge(
                    icon: hasUnlocked ? "flame.fill" : "sparkles",
                    isSystemImage: true,
                    color: hasUnlocked ? .peach : .lavender,
                    size: 48
                )

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text(TrophyKind.ignition.title)
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                    Text(TrophyKind.ignition.subtitle)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                Spacer()

                Text(hasUnlocked ? "Unlocked" : "Locked")
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(hasUnlocked ? YolloaColor.success : YolloaColor.tertiaryInk)
            }
            .padding(YolloaSpacing.md)
            .yolloaCardStyle()

            SlideToUnlockBar(
                title: hasUnlocked ? "Streak started!" : "Start my streak",
                onUnlock: onUnlock
            )
        }
    }
}
