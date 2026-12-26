import SwiftData
import SwiftUI

/// Primary App Settings screen matching Screens 02 & 03 with Cosmic Latte (`#FFF8E7`) + Ink (`#111111`) overrides.
public struct AppSettingsView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel: SettingsViewModel?
    private let injectedViewModel: SettingsViewModel?

    public let onOpenCalendars: (() -> Void)?
    public let onOpenWidgets: (() -> Void)?
    public let onOpenLegal: (() -> Void)?
    public let onOpenLegalDocument: ((LegalDocumentKind) -> Void)?
    public let onReplayOnboarding: (() -> Void)?

    public init(
        viewModel: SettingsViewModel? = nil,
        onOpenCalendars: (() -> Void)? = nil,
        onOpenWidgets: (() -> Void)? = nil,
        onOpenLegal: (() -> Void)? = nil,
        onOpenLegalDocument: ((LegalDocumentKind) -> Void)? = nil,
        onReplayOnboarding: (() -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.onOpenCalendars = onOpenCalendars
        self.onOpenWidgets = onOpenWidgets
        self.onOpenLegal = onOpenLegal
        self.onOpenLegalDocument = onOpenLegalDocument
        self.onReplayOnboarding = onReplayOnboarding
        _fallbackViewModel = State(initialValue: viewModel == nil ? SettingsViewModel() : nil)
    }

    private var activeViewModel: SettingsViewModel {
        if let injectedViewModel {
            return injectedViewModel
        }
        if let fallbackViewModel {
            return fallbackViewModel
        }
        return SettingsViewModel()
    }

    public var body: some View {
        VStack(spacing: 0) {
            settingsHeaderBar

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.xl) {
                    feedbackBanner
                    profileSection
                    externalConnectionsSection
                    appearanceSection
                    appSettingsSection
                    otherSection
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.sm)
                .padding(.bottom, NebliiSpacing.xl)
            }
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: activeSheetBinding) { sheet in
            sheetDestination(for: sheet)
        }
    }
}

private extension AppSettingsView {
    var settingsHeaderBar: some View {
        GlassEffectContainer(spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
                .accessibilityLabel("Back")
                .accessibilityHint("Returns to the previous screen")

                Text("Settings")
                    .font(NebliiTypography.screenNavTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Spacer()
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, NebliiSpacing.xs)
        }
    }

    var activeSheetBinding: Binding<SettingsActiveSheet?> {
        Binding(
            get: { activeViewModel.activeSheet },
            set: { activeViewModel.activeSheet = $0 }
        )
    }

    @ViewBuilder
    var feedbackBanner: some View {
        if let error = activeViewModel.errorMessage, !error.isEmpty {
            SettingsFeedbackBanner(text: error, isError: true)
                .nebliiAutoDismiss(id: "err-\(error)", after: .seconds(4.5)) {
                    activeViewModel.errorMessage = nil
                }
        } else if let status = activeViewModel.statusMessage, !status.isEmpty {
            SettingsFeedbackBanner(text: status, isError: false)
                .nebliiAutoDismiss(id: "status-\(status)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }

    var profileSection: some View {
        SettingsProfileSection(
            displayName: profiles.first?.displayName ?? "Neblii Friend",
            onEditName: { activeViewModel.activeSheet = .editProfileName }
        )
    }

    var externalConnectionsSection: some View {
        SettingsExternalConnectionsSection(
            onOpenCalendars: { onOpenCalendars?() },
            onOpenAppleReminder: { activeViewModel.activeSheet = .appleReminders }
        )
    }

    var appearanceSection: some View {
        let profile = profiles.first
        let currentAppearance = AppAppearancePreference(rawPreference: profile?.preferredAppearanceRaw ?? "system")
        let currentFont = SettingsFontStyle(rawPreference: profile?.preferredFontStyleRaw ?? "default")
        return SettingsAppearanceSection(
            appearance: currentAppearance,
            hapticsEnabled: profile?.hapticsEnabled ?? true,
            fontStyle: currentFont,
            onSelectAppearance: { option in
                activeViewModel.updateAppearance(option, profile: ensureActiveProfile(), in: modelContext)
            },
            onSelectHaptics: { enabled in
                activeViewModel.updateHapticsEnabled(enabled, profile: ensureActiveProfile(), in: modelContext)
            },
            onOpenFontSettings: { activeViewModel.activeSheet = .fontSettings },
            onOpenTheme: { activeViewModel.activeSheet = .themeSettings },
            onOpenAppIcon: { activeViewModel.activeSheet = .appIconSettings }
        )
    }

    var appSettingsSection: some View {
        let profile = profiles.first
        let layout = SettingsCalendarLayout(rawPreference: profile?.calendarLayoutRaw ?? "timeline")
        let firstDay = SettingsFirstDayOfWeek(rawPreference: profile?.firstDayOfWeekRaw ?? "automatic")
        return SettingsAppSettingsSection(
            calendarLayout: layout,
            firstDayOfWeek: firstDay,
            notificationsEnabled: profile?.notificationsEnabled ?? false,
            appBlockingSummary: AppBlockingStore.shared.configuration.summaryText,
            onSelectCalendarLayout: { option in
                activeViewModel.updateCalendarLayout(option, profile: ensureActiveProfile(), in: modelContext)
            },
            onSelectFirstDayOfWeek: { option in
                activeViewModel.updateFirstDayOfWeek(option, profile: ensureActiveProfile(), in: modelContext)
            },
            onOpenNotifications: { activeViewModel.activeSheet = .notificationsSettings },
            onOpenSounds: { activeViewModel.activeSheet = .soundsSettings },
            onOpenAppBlocking: { activeViewModel.activeSheet = .appBlocking }
        )
    }

    var otherSection: some View {
        SettingsOtherSection(
            onOpenPrivacyPolicy: { openLegalDocument(.privacyPolicy) },
            onOpenTermsOfService: { openLegalDocument(.termsOfService) }
        )
    }

    @ViewBuilder
    func sheetDestination(for sheet: SettingsActiveSheet) -> some View {
        switch sheet {
        case .editProfileName:
            EditProfileNameSheet(initialName: profiles.first?.displayName ?? "") { newName in
                activeViewModel.updateDisplayName(newName, profile: ensureActiveProfile(), in: modelContext)
            }
        case .appleReminders:
            AppleRemindersInfoSheet()
        case .fontSettings:
            SettingsOptionPickerSheet(
                title: "Font settings",
                options: SettingsFontStyle.allCases,
                selected: SettingsFontStyle(rawPreference: profiles.first?.preferredFontStyleRaw ?? "default"),
                titleForOption: \.displayName,
                subtitleForOption: \.subtitle,
                onSelect: { style in
                    activeViewModel.updateFontStyle(style, profile: ensureActiveProfile(), in: modelContext)
                }
            )
        case .themeSettings:
            SettingsOptionPickerSheet(
                title: "Theme",
                options: SettingsThemeOption.allCases,
                selected: SettingsThemeOption(rawPreference: profiles.first?.preferredThemeRaw ?? "cosmicLatte"),
                titleForOption: \.displayName,
                subtitleForOption: \.subtitle,
                onSelect: { theme in
                    activeViewModel.updateTheme(theme, profile: ensureActiveProfile(), in: modelContext)
                }
            )
        case .appIconSettings:
            SettingsOptionPickerSheet(
                title: "App icon",
                options: SettingsAppIconOption.allCases,
                selected: SettingsAppIconOption(rawPreference: profiles.first?.preferredAppIconRaw ?? "default"),
                titleForOption: \.displayName,
                subtitleForOption: \.subtitle,
                onSelect: { icon in
                    activeViewModel.updateAppIcon(icon, profile: ensureActiveProfile(), in: modelContext)
                }
            )
        case .notificationsSettings:
            SettingsNotificationsSheet(isEnabled: profiles.first?.notificationsEnabled ?? false) { enabled in
                activeViewModel.updateNotificationsEnabled(enabled, profile: ensureActiveProfile(), in: modelContext)
            }
        case .soundsSettings:
            SettingsOptionPickerSheet(
                title: "Sounds",
                options: SoundscapeKind.allCases,
                selected: profiles.first?.preferredSoundscape ?? .lofiBeats,
                titleForOption: \.displayName,
                subtitleForOption: \.subtitle,
                onSelect: { soundscape in
                    activeViewModel.updatePreferredSoundscape(soundscape, profile: ensureActiveProfile(), in: modelContext)
                }
            )
        case .appBlocking:
            SettingsAppBlockingSheet(store: AppBlockingStore.shared)
        }
    }

    func ensureActiveProfile() -> UserProfile {
        if let existing = profiles.first {
            return existing
        }
        let created = UserProfile()
        modelContext.insert(created)
        modelContext.nebliiSave(operation: "AppSettingsView")
        return created
    }

    func openLegalDocument(_ kind: LegalDocumentKind) {
        if let onOpenLegalDocument {
            onOpenLegalDocument(kind)
        } else {
            onOpenLegal?()
        }
    }
}
