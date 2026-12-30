import SwiftUI

/// Step 1: Grok-Bot-styled editorial welcome introducing the Cosmic Latte squircle AI companion and 7-day free trial.
struct OnboardingWelcomeStepView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            VStack(spacing: LiviiSpacing.sm) {
                LiviiOrbMascotView(mood: .waving, size: 88)

                Text("7-DAY UNLIMITED FREE TRIAL")
                    .font(LiviiTypography.microLabel)
                    .tracking(0.9)
                    .foregroundStyle(LiviiColor.warmCream)
                    .padding(.horizontal, LiviiSpacing.sm)
                    .padding(.vertical, 5)
                    .background(LiviiColor.oledElevated, in: Capsule())
                    .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))

                Text("Try every Livii feature unlimited for 7 days—no card needed.")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LiviiSpacing.md)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LiviiSpacing.md)
            .liviiCardStyle()

            VStack(spacing: LiviiSpacing.sm) {
                highlightRow(
                    systemImage: "sparkles",
                    color: .cream,
                    title: "7 days unlimited, then free limited mode",
                    detail: "Explore full private AI and planning for 7 days. Keep using core planning after, or unlock Lifetime."
                )
                highlightRow(
                    systemImage: "calendar.day.timeline.left",
                    color: .butter,
                    title: "Visual day timeline",
                    detail: "See morning, day, and evening anchors without calendar clutter."
                )
                highlightRow(
                    systemImage: "timer",
                    color: .sky,
                    title: "Gentle focus timers",
                    detail: "Stay anchored with soothing soundscapes and soft progress rings."
                )
                highlightRow(
                    systemImage: "checklist",
                    color: .sage,
                    title: "Zero-guilt routines",
                    detail: "Flexible lists and small wins that adapt to your energy."
                )
            }
        }
    }

    private func highlightRow(
        systemImage: String,
        color: LiviiBadgeColor,
        title: String,
        detail: String
    ) -> some View {
        HStack(spacing: LiviiSpacing.md) {
            LiviiIconBadge(icon: systemImage, isSystemImage: true, color: color, size: 44)

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                Text(title)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                Text(detail)
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, LiviiSpacing.sm)
        .liviiCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Step 2: Planning style picker backed by `PlanningStyle`.
struct OnboardingPlanningStyleStepView: View {
    @Binding var selectedStyle: PlanningStyle

    var body: some View {
        VStack(spacing: LiviiSpacing.sm) {
            ForEach(PlanningStyle.allCases) { style in
                let isSelected = selectedStyle == style
                Button {
                    selectedStyle = style
                } label: {
                    HStack(spacing: LiviiSpacing.md) {
                        LiviiIconBadge(
                            icon: style.emoji,
                            color: isSelected ? .cream : .butter,
                            size: 46
                        )

                        VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                            Text(style.title)
                                .font(LiviiTypography.cardTitle)
                                .foregroundStyle(LiviiColor.primaryInk)
                            Text(style.subtitle)
                                .font(LiviiTypography.cardSubtitle)
                                .foregroundStyle(LiviiColor.secondaryInk)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: LiviiSpacing.xs)

                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(
                                isSelected ? LiviiColor.warmCream : LiviiColor.tertiaryInk
                            )
                            .accessibilityHidden(true)
                    }
                    .padding(LiviiSpacing.md)
                    .frame(minHeight: 68)
                    .background(
                        isSelected ? LiviiColor.cosmicLatteSoft : LiviiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                            .strokeBorder(
                                isSelected ? LiviiColor.warmCream : LiviiColor.hairlineBorder,
                                lineWidth: isSelected ? 1.5 : 1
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

/// Step 3: Daytime routine chip picker with "Suggest for me" helper.
struct OnboardingRoutinePickerStepView: View {
    let chips: [OnboardingRoutineChip]
    let selectedIDs: Set<String>
    let onSuggest: () -> Void
    let onToggle: (OnboardingRoutineChip) -> Void

    private let columns = [
        GridItem(.adaptive(minimum: 150), spacing: LiviiSpacing.sm)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            HStack {
                LiviiSecondaryButton(
                    title: "Suggest for me",
                    leadingSystemImage: "sparkles",
                    action: onSuggest
                )
                .accessibilityHint("Selects a balanced set of morning, day, and evening anchors")

                Spacer()

                Text("\(selectedIDs.count) chosen")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .accessibilityLabel("\(selectedIDs.count) routines selected")
            }

            LazyVGrid(columns: columns, spacing: LiviiSpacing.sm) {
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
            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                HStack(spacing: LiviiSpacing.xs) {
                    LiviiIconBadge(icon: chip.emoji, color: chip.badgeColor, size: 34)
                    Spacer(minLength: 0)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(
                            isSelected ? LiviiColor.warmCream : LiviiColor.tertiaryInk
                        )
                        .accessibilityHidden(true)
                }

                Text(chip.title)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("\(chip.section.displayTitle) • \(chip.durationMinutes)m")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
            .padding(LiviiSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .background(
                isSelected ? LiviiColor.cosmicLatteSoft : LiviiColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? LiviiColor.warmCream : LiviiColor.hairlineBorder,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(chip.title), \(chip.section.displayTitle), \(chip.durationMinutes) minutes")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Step 4: Notification permission step with Grok-Bot-styled companion preview card.
struct OnboardingNotificationStepView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    let status: OnboardingNotificationStatus
    let errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
            VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
                HStack(spacing: LiviiSpacing.sm) {
                    LiviiOrbMascotView(mood: .idle, size: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Livii")
                            .font(LiviiTypography.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(LiviiColor.secondaryInk)
                        Text("Lunch starts in 10 min.")
                            .font(LiviiTypography.cardTitle)
                            .foregroundStyle(LiviiColor.primaryInk)
                    }

                    Spacer()

                    Text("now")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.tertiaryInk)
                }

                Text("Time to save your notes and ease into a nourishing midday break.")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
            .padding(LiviiSpacing.md)
            .background(
                reduceTransparency ? LiviiColor.elevatedSurface : .clear,
                in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
            )
            .glassEffect(
                reduceTransparency ? .identity : .regular,
                in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                    .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Notification preview: Lunch starts in 10 minutes")

            if status == .authorized {
                Label("Notifications enabled", systemImage: "checkmark.circle.fill")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.success)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
        }
    }
}

/// Step 5: Squircle companion transition and SlideToUnlockBar for unlocking First Spark.
struct OnboardingStreakUnlockStepView: View {
    let hasUnlocked: Bool
    let onUnlock: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
            HStack(spacing: LiviiSpacing.md) {
                LiviiOrbMascotView(mood: hasUnlocked ? .happy : .waving, size: 78)

                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text(hasUnlocked ? "First Spark unlocked!" : "Ready when you are")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text(
                        hasUnlocked
                            ? "Your streak has started—day 1 is lit."
                            : "Slide the pill below to start your gentle streak."
                    )
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
                }
            }
            .padding(LiviiSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liviiCardStyle()

            HStack(spacing: LiviiSpacing.md) {
                LiviiIconBadge(
                    icon: hasUnlocked ? "flame.fill" : "sparkles",
                    isSystemImage: true,
                    color: hasUnlocked ? .cream : .butter,
                    size: 48
                )

                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text("First Spark")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text("Complete your very first planned task")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }

                Spacer()

                Text(hasUnlocked ? "Unlocked" : "Locked")
                    .font(LiviiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(hasUnlocked ? LiviiColor.success : LiviiColor.tertiaryInk)
            }
            .padding(LiviiSpacing.md)
            .liviiCardStyle()

            SlideToUnlockBar(
                title: hasUnlocked ? "Streak started!" : "Start my streak",
                onUnlock: onUnlock
            )
        }
    }
}

/// Step 6: Optional local display name step with 7-day unlimited trial summary (zero accounts, zero cloud sync).
struct OnboardingLocalNameStepView: View {
    @Binding var preferredName: String

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
            HStack(spacing: LiviiSpacing.md) {
                LiviiOrbMascotView(mood: .happy, size: 74)

                VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                    Text("Your 7-day unlimited trial starts today")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text(
                        "Try all of Livii unlimited for 7 days, 100% on-device. "
                            + "After 7 days, keep using core planning with limited features or unlock Lifetime."
                    )
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
                }
            }
            .padding(LiviiSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liviiCardStyle()

            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                Text("Your name (optional)")
                    .font(LiviiTypography.sectionPill)
                    .foregroundStyle(LiviiColor.secondaryInk)

                TextField("e.g. Alex", text: $preferredName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .foregroundStyle(LiviiColor.primaryInk)
                    .padding(LiviiSpacing.md)
                    .background(
                        LiviiColor.elevatedSurface,
                        in: RoundedRectangle(cornerRadius: LiviiRadius.md, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LiviiRadius.md, style: .continuous)
                            .strokeBorder(LiviiColor.controlBorder, lineWidth: 1)
                    )
                    .accessibilityLabel("Your name")
            }
        }
    }
}
