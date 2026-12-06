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
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            displayNameRow
            Divider().overlay(TiimoColor.divider)
            appearanceSelector
            Divider().overlay(TiimoColor.divider)
            planningStyleRow
            Divider().overlay(TiimoColor.divider)
            togglesGroup
            Divider().overlay(TiimoColor.divider)
            soundscapeRow
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var displayNameRow: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Display Name")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.secondaryInk)

            HStack(spacing: TiimoSpacing.xs) {
                TextField("Your name", text: $displayNameDraft)
                    .textContentType(.name)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        TiimoColor.canvas,
                        in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                            .strokeBorder(TiimoColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Display name")

                Button("Save", action: handlers.onSaveName)
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(TiimoColor.invertedInk)
                    .padding(.horizontal, TiimoSpacing.md)
                    .frame(minHeight: 44)
                    .background(TiimoColor.periwinkleAccent, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityLabel("Save display name")
            }
        }
    }

    private var appearanceSelector: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Appearance")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.secondaryInk)

            let current = AppAppearancePreference(rawPreference: profile.preferredAppearanceRaw)
            HStack(spacing: TiimoSpacing.xs) {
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
                                .font(TiimoTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface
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
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Text(profile.planningStyle.subtitle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer(minLength: TiimoSpacing.xs)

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
                        .font(TiimoTypography.caption)
                        .fontWeight(.semibold)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(TiimoColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Planning style: \(profile.planningStyle.title)")
        }
    }

    private var togglesGroup: some View {
        VStack(spacing: TiimoSpacing.sm) {
            Toggle(
                "24-Hour Clock",
                isOn: Binding(
                    get: { profile.use24HourClock },
                    set: handlers.onToggle24HourClock
                )
            )
            .tint(TiimoColor.periwinkleAccent)

            Toggle(
                "Gentle Notifications",
                isOn: Binding(
                    get: { profile.notificationsEnabled },
                    set: handlers.onToggleNotifications
                )
            )
            .tint(TiimoColor.periwinkleAccent)

            Toggle(
                "Tactile Haptics",
                isOn: Binding(
                    get: { profile.hapticsEnabled },
                    set: handlers.onToggleHaptics
                )
            )
            .tint(TiimoColor.periwinkleAccent)
        }
        .font(TiimoTypography.cardTitle)
        .foregroundStyle(TiimoColor.primaryInk)
    }

    private var soundscapeRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Focus Soundscape")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Text(profile.preferredSoundscape.subtitle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer(minLength: TiimoSpacing.xs)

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
                        .font(TiimoTypography.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(TiimoColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Default focus soundscape: \(profile.preferredSoundscape.displayName)")
        }
    }
}
