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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            displayNameRow
            Divider().overlay(YolloaColor.divider)
            appearanceSelector
            Divider().overlay(YolloaColor.divider)
            planningStyleRow
            Divider().overlay(YolloaColor.divider)
            togglesGroup
            Divider().overlay(YolloaColor.divider)
            soundscapeRow
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var displayNameRow: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Display Name")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)

            HStack(spacing: YolloaSpacing.xs) {
                TextField("Your name", text: $displayNameDraft)
                    .textContentType(.name)
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        YolloaColor.canvas,
                        in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                            .strokeBorder(YolloaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Display name")

                Button("Save", action: handlers.onSaveName)
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(YolloaColor.invertedInk)
                    .padding(.horizontal, YolloaSpacing.md)
                    .frame(minHeight: 44)
                    .background(YolloaColor.periwinkleAccent, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityLabel("Save display name")
            }
        }
    }

    private var appearanceSelector: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Appearance")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)

            let current = AppAppearancePreference(rawPreference: profile.preferredAppearanceRaw)
            HStack(spacing: YolloaSpacing.xs) {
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
                                .font(YolloaTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface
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
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Text(profile.planningStyle.subtitle)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: YolloaSpacing.xs)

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
                        .font(YolloaTypography.caption)
                        .fontWeight(.semibold)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.sm)
                .frame(minHeight: 44)
                .background(YolloaColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Planning style: \(profile.planningStyle.title)")
        }
    }

    private var togglesGroup: some View {
        VStack(spacing: YolloaSpacing.sm) {
            Toggle(
                "24-Hour Clock",
                isOn: Binding(
                    get: { profile.use24HourClock },
                    set: handlers.onToggle24HourClock
                )
            )
            .tint(YolloaColor.periwinkleAccent)

            Toggle(
                "Gentle Notifications",
                isOn: Binding(
                    get: { profile.notificationsEnabled },
                    set: handlers.onToggleNotifications
                )
            )
            .tint(YolloaColor.periwinkleAccent)

            Toggle(
                "Tactile Haptics",
                isOn: Binding(
                    get: { profile.hapticsEnabled },
                    set: handlers.onToggleHaptics
                )
            )
            .tint(YolloaColor.periwinkleAccent)
        }
        .font(YolloaTypography.cardTitle)
        .foregroundStyle(YolloaColor.primaryInk)
    }

    private var soundscapeRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Focus Soundscape")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Text(profile.preferredSoundscape.subtitle)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: YolloaSpacing.xs)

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
                        .font(YolloaTypography.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.sm)
                .frame(minHeight: 44)
                .background(YolloaColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Default focus soundscape: \(profile.preferredSoundscape.displayName)")
        }
    }
}
