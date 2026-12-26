import SwiftUI

/// Step 1: Editorial welcome surface introducing Neblii's calm planning philosophy.
struct OnboardingWelcomeStepView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
            HStack {
                Spacer()
                NebliiOrbMascotView(mood: .waving, size: 96)
                Spacer()
            }
            .padding(.vertical, NebliiSpacing.sm)

            VStack(spacing: NebliiSpacing.sm) {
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
        color: NebliiBadgeColor,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: NebliiSpacing.md) {
            NebliiIconBadge(icon: emoji, color: color, size: 44)

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text(title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Text(detail)
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Step 2: Planning style picker backed by `PlanningStyle`.
struct OnboardingPlanningStyleStepView: View {
    @Binding var selectedStyle: PlanningStyle

    var body: some View {
        VStack(spacing: NebliiSpacing.sm) {
            ForEach(PlanningStyle.allCases) { style in
                let isSelected = selectedStyle == style
                Button {
                    selectedStyle = style
                } label: {
                    HStack(spacing: NebliiSpacing.md) {
                        NebliiIconBadge(
                            icon: style.emoji,
                            color: isSelected ? .lavender : .cream,
                            size: 46
                        )

                        VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                            Text(style.title)
                                .font(NebliiTypography.cardTitle)
                                .foregroundStyle(NebliiColor.primaryInk)
                            Text(style.subtitle)
                                .font(NebliiTypography.cardSubtitle)
                                .foregroundStyle(NebliiColor.secondaryInk)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: NebliiSpacing.xs)

                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(
                                isSelected ? NebliiColor.periwinkleAccent : NebliiColor.tertiaryInk
                            )
                            .accessibilityHidden(true)
                    }
                    .padding(NebliiSpacing.md)
                    .frame(minHeight: 68)
                    .background(
                        isSelected ? NebliiColor.lavenderSurface : NebliiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                            .strokeBorder(
                                isSelected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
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
        GridItem(.adaptive(minimum: 150), spacing: NebliiSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            HStack {
                NebliiSecondaryButton(
                    title: "✨ Suggest for me",
                    action: onSuggest
                )
                .accessibilityHint("Selects a balanced set of morning, day, and evening anchors")

                Spacer()

                Text("\(selectedIDs.count) chosen")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .accessibilityLabel("\(selectedIDs.count) routines selected")
            }

            LazyVGrid(columns: columns, spacing: NebliiSpacing.sm) {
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
            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                HStack(spacing: NebliiSpacing.xs) {
                    NebliiIconBadge(icon: chip.emoji, color: chip.badgeColor, size: 34)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(
                            isSelected ? NebliiColor.periwinkleAccent : NebliiColor.tertiaryInk
                        )
                        .accessibilityHidden(true)
                }

                Text(chip.title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(chip.section.displayTitle) • \(chip.durationMinutes)m")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
            .padding(NebliiSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .background(
                isSelected ? NebliiColor.lavenderSurface : NebliiColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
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
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let status: OnboardingNotificationStatus
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
            VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
                HStack(spacing: NebliiSpacing.sm) {
                    NebliiIconBadge(icon: "🥗", color: .sage, size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Neblii")
                            .font(NebliiTypography.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(NebliiColor.secondaryInk)
                        Text("Lunch starts in 10 min.")
                            .font(NebliiTypography.cardTitle)
                            .foregroundStyle(NebliiColor.primaryInk)
                    }

                    Spacer()

                    Text("now")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.tertiaryInk)
                }

                Text("Time to save your notes and ease into a nourishing midday break.")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
            .padding(NebliiSpacing.md)
            .background(
                reduceTransparency ? NebliiColor.elevatedSurface : .clear,
                in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
            )
            .glassEffect(
                reduceTransparency ? .identity : .regular,
                in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Notification preview: Lunch starts in 10 minutes")

            if status == .authorized {
                Label("Notifications enabled", systemImage: "checkmark.circle.fill")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.success)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
    }
}

/// Step 5: Mascot transition and SlideToUnlockBar for unlocking First Spark (Ignition).
struct OnboardingStreakUnlockStepView: View {
    let hasUnlocked: Bool
    let onUnlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(mood: hasUnlocked ? .happy : .waving, size: 76)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text(hasUnlocked ? "First Spark unlocked!" : "Ready when you are")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text(
                        hasUnlocked
                            ? "Your streak has started—day 1 is lit."
                            : "Slide the pill below to start your gentle streak."
                    )
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
                }
            }
            .padding(NebliiSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nebliiCardStyle()

            HStack(spacing: NebliiSpacing.md) {
                NebliiIconBadge(
                    icon: hasUnlocked ? "flame.fill" : "sparkles",
                    isSystemImage: true,
                    color: hasUnlocked ? .peach : .lavender,
                    size: 48
                )

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text("First Spark")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text("Complete your very first planned task")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer()

                Text(hasUnlocked ? "Unlocked" : "Locked")
                    .font(NebliiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(hasUnlocked ? NebliiColor.success : NebliiColor.tertiaryInk)
            }
            .padding(NebliiSpacing.md)
            .nebliiCardStyle()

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
        VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(mood: .happy, size: 72)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text("100% on-device")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Text("No account, no email, and no cloud sync—just your private space.")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }
            .padding(NebliiSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .nebliiCardStyle()

            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("Your name (optional)")
                    .font(NebliiTypography.sectionPill)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("e.g. Alex", text: $preferredName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .foregroundStyle(NebliiColor.primaryInk)
                    .padding(NebliiSpacing.md)
                    .background(
                        NebliiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Your name")
            }
        }
    }
}
