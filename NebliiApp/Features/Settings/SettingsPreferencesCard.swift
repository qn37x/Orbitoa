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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            displayNameRow
            Divider().overlay(NebliiColor.divider)
            appearanceSelector
            Divider().overlay(NebliiColor.divider)
            planningStyleRow
            Divider().overlay(NebliiColor.divider)
            togglesGroup
            Divider().overlay(NebliiColor.divider)
            soundscapeRow
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private var displayNameRow: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Display Name")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)

            HStack(spacing: NebliiSpacing.xs) {
                TextField("Your name", text: $displayNameDraft)
                    .textContentType(.name)
                    .padding(.horizontal, NebliiSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        NebliiColor.canvas,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Display name")

                Button("Save", action: handlers.onSaveName)
                    .font(NebliiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(NebliiColor.invertedInk)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 44)
                    .background(NebliiColor.periwinkleAccent, in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityLabel("Save display name")
            }
        }
    }

    private var appearanceSelector: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Appearance")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)

            let current = AppAppearancePreference(rawPreference: profile.preferredAppearanceRaw)
            HStack(spacing: NebliiSpacing.xs) {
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
                                .font(NebliiTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface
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
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Text(profile.planningStyle.subtitle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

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
                        .font(NebliiTypography.caption)
                        .fontWeight(.semibold)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2)
                        .accessibilityHidden(true)
                }
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.sm)
                .frame(minHeight: 44)
                .background(NebliiColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Planning style: \(profile.planningStyle.title)")
        }
    }

    private var togglesGroup: some View {
        VStack(spacing: NebliiSpacing.sm) {
            Toggle(
                "24-Hour Clock",
                isOn: Binding(
                    get: { profile.use24HourClock },
                    set: handlers.onToggle24HourClock
                )
            )
            .tint(NebliiColor.periwinkleAccent)

            Toggle(
                "Gentle Notifications",
                isOn: Binding(
                    get: { profile.notificationsEnabled },
                    set: handlers.onToggleNotifications
                )
            )
            .tint(NebliiColor.periwinkleAccent)

            Toggle(
                "Tactile Haptics",
                isOn: Binding(
                    get: { profile.hapticsEnabled },
                    set: handlers.onToggleHaptics
                )
            )
            .tint(NebliiColor.periwinkleAccent)
        }
        .font(NebliiTypography.cardTitle)
        .foregroundStyle(NebliiColor.primaryInk)
    }

    private var soundscapeRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Focus Soundscape")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Text(profile.preferredSoundscape.subtitle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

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
                        .font(NebliiTypography.caption)
                        .fontWeight(.semibold)
                }
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.sm)
                .frame(minHeight: 44)
                .background(NebliiColor.lavenderSurface, in: Capsule())
            }
            .accessibilityLabel("Default focus soundscape: \(profile.preferredSoundscape.displayName)")
        }
    }
}
