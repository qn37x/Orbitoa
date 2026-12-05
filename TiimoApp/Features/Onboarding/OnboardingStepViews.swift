import SwiftUI

/// Step 1: Editorial welcome surface introducing Tiimo's calm planning philosophy.
struct OnboardingWelcomeStepView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
            HStack {
                Spacer()
                TiimoOrbMascotView(mood: .waving, size: 96)
                Spacer()
            }
            .padding(.vertical, TiimoSpacing.sm)

            VStack(spacing: TiimoSpacing.sm) {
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
        color: TiimoBadgeColor,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: TiimoSpacing.md) {
            TiimoIconBadge(icon: emoji, color: color, size: 44)

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text(title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Text(detail)
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Step 2: Planning style picker backed by `PlanningStyle`.
struct OnboardingPlanningStyleStepView: View {
    @Binding var selectedStyle: PlanningStyle

    var body: some View {
        VStack(spacing: TiimoSpacing.sm) {
            ForEach(PlanningStyle.allCases) { style in
                let isSelected = selectedStyle == style
                Button {
                    selectedStyle = style
                } label: {
                    HStack(spacing: TiimoSpacing.md) {
                        TiimoIconBadge(
                            icon: style.emoji,
                            color: isSelected ? .lavender : .cream,
                            size: 46
                        )

                        VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                            Text(style.title)
                                .font(TiimoTypography.cardTitle)
                                .foregroundStyle(TiimoColor.primaryInk)
                            Text(style.subtitle)
                                .font(TiimoTypography.cardSubtitle)
                                .foregroundStyle(TiimoColor.secondaryInk)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: TiimoSpacing.xs)

                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(
                                isSelected ? TiimoColor.periwinkleAccent : TiimoColor.tertiaryInk
                            )
                            .accessibilityHidden(true)
                    }
                    .padding(TiimoSpacing.md)
                    .frame(minHeight: 68)
                    .background(
                        isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                            .strokeBorder(
                                isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
        GridItem(.adaptive(minimum: 150), spacing: TiimoSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            HStack {
                TiimoSecondaryButton(
                    title: "✨ Suggest for me",
                    action: onSuggest
                )
                .accessibilityHint("Selects a balanced set of morning, day, and evening anchors")

                Spacer()

                Text("\(selectedIDs.count) chosen")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .accessibilityLabel("\(selectedIDs.count) routines selected")
            }

            LazyVGrid(columns: columns, spacing: TiimoSpacing.sm) {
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
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                HStack(spacing: TiimoSpacing.xs) {
                    TiimoIconBadge(icon: chip.emoji, color: chip.badgeColor, size: 34)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(
                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.tertiaryInk
                        )
                        .accessibilityHidden(true)
                }

                Text(chip.title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(chip.section.displayTitle) • \(chip.durationMinutes)m")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
            .padding(TiimoSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .background(
                isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
        VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
            VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
                HStack(spacing: TiimoSpacing.sm) {
                    TiimoIconBadge(icon: "🥗", color: .sage, size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Tiimo")
                            .font(TiimoTypography.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(TiimoColor.secondaryInk)
                        Text("Lunch starts in 10 min.")
                            .font(TiimoTypography.cardTitle)
                            .foregroundStyle(TiimoColor.primaryInk)
                    }

                    Spacer()

                    Text("now")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.tertiaryInk)
                }

                Text("Time to save your notes and ease into a nourishing midday break.")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
            .padding(TiimoSpacing.md)
            .tiimoGlassSurface()
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Notification preview: Lunch starts in 10 minutes")

            if status == .authorized {
                Label("Notifications enabled", systemImage: "checkmark.circle.fill")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.success)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
        }
    }
}

/// Step 5: Mascot transition and SlideToUnlockBar for unlocking First Spark (Ignition).
struct OnboardingStreakUnlockStepView: View {
    let hasUnlocked: Bool
    let onUnlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
            HStack(spacing: TiimoSpacing.md) {
                TiimoOrbMascotView(mood: hasUnlocked ? .happy : .waving, size: 76)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text(hasUnlocked ? "First Spark unlocked!" : "Ready when you are")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                    Text(
                        hasUnlocked
                            ? "Your streak has started—day 1 is lit."
                            : "Slide the purple pill below to earn your Ignition trophy."
                    )
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                }
            }
            .padding(TiimoSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .tiimoCardStyle()

            HStack(spacing: TiimoSpacing.md) {
                TiimoIconBadge(
                    icon: hasUnlocked ? "flame.fill" : "sparkles",
                    isSystemImage: true,
                    color: hasUnlocked ? .peach : .lavender,
                    size: 48
                )

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text(TrophyKind.ignition.title)
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                    Text(TrophyKind.ignition.subtitle)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                Spacer()

                Text(hasUnlocked ? "Unlocked" : "Locked")
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(hasUnlocked ? TiimoColor.success : TiimoColor.tertiaryInk)
            }
            .padding(TiimoSpacing.md)
            .tiimoCardStyle()

            SlideToUnlockBar(
                title: hasUnlocked ? "Streak started!" : "Start my streak",
                onUnlock: onUnlock
            )
        }
    }
}
