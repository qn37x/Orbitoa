import SwiftUI

/// Step 1: Editorial welcome surface introducing Orbitoa's calm planning philosophy.
struct OnboardingWelcomeStepView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            HStack {
                Spacer()
                OrbitoaOrbMascotView(mood: .waving, size: 96)
                Spacer()
            }
            .padding(.vertical, OrbitoaSpacing.sm)

            VStack(spacing: OrbitoaSpacing.sm) {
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
        color: OrbitoaBadgeColor,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: OrbitoaSpacing.md) {
            OrbitoaIconBadge(icon: emoji, color: color, size: 44)

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text(title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Text(detail)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Step 2: Planning style picker backed by `PlanningStyle`.
struct OnboardingPlanningStyleStepView: View {
    @Binding var selectedStyle: PlanningStyle

    var body: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            ForEach(PlanningStyle.allCases) { style in
                let isSelected = selectedStyle == style
                Button {
                    selectedStyle = style
                } label: {
                    HStack(spacing: OrbitoaSpacing.md) {
                        OrbitoaIconBadge(
                            icon: style.emoji,
                            color: isSelected ? .lavender : .cream,
                            size: 46
                        )

                        VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                            Text(style.title)
                                .font(OrbitoaTypography.cardTitle)
                                .foregroundStyle(OrbitoaColor.primaryInk)
                            Text(style.subtitle)
                                .font(OrbitoaTypography.cardSubtitle)
                                .foregroundStyle(OrbitoaColor.secondaryInk)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: OrbitoaSpacing.xs)

                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(
                                isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.tertiaryInk
                            )
                            .accessibilityHidden(true)
                    }
                    .padding(OrbitoaSpacing.md)
                    .frame(minHeight: 68)
                    .background(
                        isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                            .strokeBorder(
                                isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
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
        GridItem(.adaptive(minimum: 150), spacing: OrbitoaSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack {
                OrbitoaSecondaryButton(
                    title: "✨ Suggest for me",
                    action: onSuggest
                )
                .accessibilityHint("Selects a balanced set of morning, day, and evening anchors")

                Spacer()

                Text("\(selectedIDs.count) chosen")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .accessibilityLabel("\(selectedIDs.count) routines selected")
            }

            LazyVGrid(columns: columns, spacing: OrbitoaSpacing.sm) {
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
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    OrbitoaIconBadge(icon: chip.emoji, color: chip.badgeColor, size: 34)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(
                            isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.tertiaryInk
                        )
                        .accessibilityHidden(true)
                }

                Text(chip.title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(chip.section.displayTitle) • \(chip.durationMinutes)m")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
            .padding(OrbitoaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .background(
                isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
                HStack(spacing: OrbitoaSpacing.sm) {
                    OrbitoaIconBadge(icon: "🥗", color: .sage, size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Orbitoa")
                            .font(OrbitoaTypography.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                        Text("Lunch starts in 10 min.")
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(OrbitoaColor.primaryInk)
                    }

                    Spacer()

                    Text("now")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.tertiaryInk)
                }

                Text("Time to save your notes and ease into a nourishing midday break.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
            .padding(OrbitoaSpacing.md)
            .orbitoaGlassSurface()
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Notification preview: Lunch starts in 10 minutes")

            if status == .authorized {
                Label("Notifications enabled", systemImage: "checkmark.circle.fill")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.success)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
    }
}

/// Step 5: Mascot transition and SlideToUnlockBar for unlocking First Spark (Ignition).
struct OnboardingStreakUnlockStepView: View {
    let hasUnlocked: Bool
    let onUnlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: hasUnlocked ? .happy : .waving, size: 76)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(hasUnlocked ? "First Spark unlocked!" : "Ready when you are")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                    Text(
                        hasUnlocked
                            ? "Your streak has started—day 1 is lit."
                            : "Slide the pill below to start your gentle streak."
                    )
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }
            .padding(OrbitoaSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .orbitoaCardStyle()

            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaIconBadge(
                    icon: hasUnlocked ? "flame.fill" : "sparkles",
                    isSystemImage: true,
                    color: hasUnlocked ? .peach : .lavender,
                    size: 48
                )

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("First Spark")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                    Text("Complete your very first planned task")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer()

                Text(hasUnlocked ? "Unlocked" : "Locked")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(hasUnlocked ? OrbitoaColor.success : OrbitoaColor.tertiaryInk)
            }
            .padding(OrbitoaSpacing.md)
            .orbitoaCardStyle()

            SlideToUnlockBar(
                title: hasUnlocked ? "Streak started!" : "Start my streak",
                onUnlock: onUnlock
            )
        }
    }
}

/// Step 6: Optional local display name step (zero accounts, zero cloud sync).
struct OnboardingLocalNameStepView: View {
    @Binding var preferredName: String

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: .happy, size: 72)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text("100% on-device")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                    Text("No account, no email, and no cloud sync—just your private space.")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }
            .padding(OrbitoaSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .orbitoaCardStyle()

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("Your name (optional)")
                    .font(OrbitoaTypography.sectionPill)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                TextField("e.g. Alex", text: $preferredName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(OrbitoaSpacing.md)
                    .background(
                        OrbitoaColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.control, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.control, style: .continuous)
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Your name")
            }
        }
    }
}
