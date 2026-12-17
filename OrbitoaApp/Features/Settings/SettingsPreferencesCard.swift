import SwiftUI

/// Grouped preference mutation handlers for `SettingsPreferencesCard`.
public struct SettingsPreferencesHandlers {
    public let onSaveName: () -> Void
    public let onSelectAppearance: (AppAppearancePreference) -> Void
    public let onSelectPlanningStyle: (PlanningStyle) -> Void
    public let onToggle24HourClock: (Bool) -> Void
    public let onToggleNotifications: (Bool) -> Void
    public let onToggleHaptics: (Bool) -> Void
    public let onSelectSoundscape: (SoundscapeKind) -> Void

    public init(
        onSaveName: @escaping () -> Void = {},
        onSelectAppearance: @escaping (AppAppearancePreference) -> Void = { _ in },
        onSelectPlanningStyle: @escaping (PlanningStyle) -> Void = { _ in },
        onToggle24HourClock: @escaping (Bool) -> Void = { _ in },
        onToggleNotifications: @escaping (Bool) -> Void = { _ in },
        onToggleHaptics: @escaping (Bool) -> Void = { _ in },
        onSelectSoundscape: @escaping (SoundscapeKind) -> Void = { _ in }
    ) {
        self.onSaveName = onSaveName
        self.onSelectAppearance = onSelectAppearance
        self.onSelectPlanningStyle = onSelectPlanningStyle
        self.onToggle24HourClock = onToggle24HourClock
        self.onToggleNotifications = onToggleNotifications
        self.onToggleHaptics = onToggleHaptics
        self.onSelectSoundscape = onSelectSoundscape
    }
}

/// Interactive preferences card binding directly to `UserProfile` via `SettingsViewModel`.
public struct SettingsPreferencesCard: View {
    @Binding public var displayNameDraft: String
    public let profile: UserProfile
    public let handlers: SettingsPreferencesHandlers

    public init(
        displayNameDraft: Binding<String>,
        profile: UserProfile,
        handlers: SettingsPreferencesHandlers
    ) {
        _displayNameDraft = displayNameDraft
        self.profile = profile
        self.handlers = handlers
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            displayNameRow
            Divider().overlay(OrbitoaColor.divider)
            appearanceSelector
            Divider().overlay(OrbitoaColor.divider)
            planningStyleRow
            Divider().overlay(OrbitoaColor.divider)
            togglesGroup
            Divider().overlay(OrbitoaColor.divider)
            soundscapeRow
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var displayNameRow: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("Display Name")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            HStack(spacing: OrbitoaSpacing.xs) {
                TextField("Your name", text: $displayNameDraft)
                    .textContentType(.name)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        OrbitoaColor.canvas,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Display name")

                Button("Save", action: handlers.onSaveName)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(OrbitoaColor.invertedInk)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .frame(minHeight: 44)
                    .background(OrbitoaColor.periwinkleAccent, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityLabel("Save display name")
            }
        }
    }

    private var appearanceSelector: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("Appearance")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            let current = AppAppearancePreference(rawPreference: profile.preferredAppearanceRaw)
            HStack(spacing: OrbitoaSpacing.xs) {
                ForEach(AppAppearancePreference.allCases) { option in
                    let isSelected = option == current
                    Button {
                        handlers.onSelectAppearance(option)
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: option.systemImage)
                                .font(.caption)
                                .accessibilityHidden(true)
                            Text(option.displayName)
                                .font(OrbitoaTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(option.displayName) appearance")
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
    }

    private var planningStyleRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Planning Style")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Text(profile.planningStyle.subtitle)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Menu {
                ForEach(PlanningStyle.allCases) { style in
                    Button {
                        handlers.onSelectPlanningStyle(style)
                    } label: {
                        if style == profile.planningStyle {
                            Label("\(style.emoji) \(style.title)", systemImage: "checkmark")
                        } else {
                            Text("\(style.emoji) \(style.title)")
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("\(profile.planningStyle.emoji) \(profile.planningStyle.title)")
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.semibold)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Planning style: \(profile.planningStyle.title)")
        }
    }

    private var togglesGroup: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            Toggle(
                "24-Hour Clock",
                isOn: Binding(
                    get: { profile.use24HourClock },
                    set: handlers.onToggle24HourClock
                )
            )
            .tint(OrbitoaColor.periwinkleAccent)

            Toggle(
                "Gentle Notifications",
                isOn: Binding(
                    get: { profile.notificationsEnabled },
                    set: handlers.onToggleNotifications
                )
            )
            .tint(OrbitoaColor.periwinkleAccent)

            Toggle(
                "Tactile Haptics",
                isOn: Binding(
                    get: { profile.hapticsEnabled },
                    set: handlers.onToggleHaptics
                )
            )
            .tint(OrbitoaColor.periwinkleAccent)
        }
        .font(OrbitoaTypography.cardTitle)
        .foregroundStyle(OrbitoaColor.primaryInk)
    }

    private var soundscapeRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Focus Soundscape")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Text(profile.preferredSoundscape.subtitle)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Menu {
                ForEach(SoundscapeKind.allCases) { soundscape in
                    Button {
                        handlers.onSelectSoundscape(soundscape)
                    } label: {
                        Label(soundscape.displayName, systemImage: soundscape.systemImage)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: profile.preferredSoundscape.systemImage)
                        .font(.caption)
                        .accessibilityHidden(true)
                    Text(profile.preferredSoundscape.displayName)
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Default focus soundscape: \(profile.preferredSoundscape.displayName)")
        }
    }
}
