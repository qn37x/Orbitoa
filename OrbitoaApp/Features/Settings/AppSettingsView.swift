import SwiftData
import SwiftUI

/// Primary App Settings screen matching Screens 02 & 03 with Cosmic Latte (`#FFF8E7`) + Ink (`#111111`) overrides.
public struct AppSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel: SettingsViewModel?
    private let injectedViewModel: SettingsViewModel?

    public let onOpenAccount: (() -> Void)?
    public let onOpenCalendars: (() -> Void)?
    public let onOpenWidgets: (() -> Void)?
    public let onOpenDesktop: (() -> Void)?
    public let onOpenLegal: (() -> Void)?
    public let onOpenLegalDocument: ((LegalDocumentKind) -> Void)?
    public let onReplayOnboarding: (() -> Void)?
    public let onDeleteAccount: (() -> Void)?
    public let onOpenPro: (() -> Void)?

    public init(
        viewModel: SettingsViewModel? = nil,
        onOpenAccount: (() -> Void)? = nil,
        onOpenCalendars: (() -> Void)? = nil,
        onOpenWidgets: (() -> Void)? = nil,
        onOpenDesktop: (() -> Void)? = nil,
        onOpenLegal: (() -> Void)? = nil,
        onOpenLegalDocument: ((LegalDocumentKind) -> Void)? = nil,
        onReplayOnboarding: (() -> Void)? = nil,
        onDeleteAccount: (() -> Void)? = nil,
        onOpenPro: (() -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.onOpenAccount = onOpenAccount
        self.onOpenCalendars = onOpenCalendars
        self.onOpenWidgets = onOpenWidgets
        self.onOpenDesktop = onOpenDesktop
        self.onOpenLegal = onOpenLegal
        self.onOpenLegalDocument = onOpenLegalDocument
        self.onReplayOnboarding = onReplayOnboarding
        self.onDeleteAccount = onDeleteAccount
        self.onOpenPro = onOpenPro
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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xl) {
                    feedbackBanner
                    profileSection
                    externalConnectionsSection
                    appearanceSection
                    appSettingsSection
                    accountSubscriptionSection
                    otherSection
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.top, OrbitoaSpacing.sm)
                .padding(.bottom, OrbitoaSpacing.xl)
            }
            .safeAreaInset(edge: .bottom) {
                SettingsProBannerView {
                    handleOpenPro(featureTitle: "Orbitoa Pro")
                }
                .padding(.horizontal, OrbitoaSpacing.md)
                .padding(.top, OrbitoaSpacing.xs)
                .padding(.bottom, OrbitoaSpacing.sm)
            }
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: activeSheetBinding) { sheet in
            sheetDestination(for: sheet)
        }
        .alert("Sign out?", isPresented: signOutAlertBinding) {
            Button("Sign out", role: .destructive) {
                let profile = ensureActiveProfile()
                _ = activeViewModel.signOut(profile: profile, in: modelContext)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll stay in local guest mode and your tasks will remain on this device.")
        }
        .alert("Delete account?", isPresented: deleteAccountAlertBinding) {
            Button("Delete account", role: .destructive) {
                handleDeleteAccount()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This permanently erases your local profile and workspace data on this device.")
        }
    }
}

private extension AppSettingsView {
    var settingsHeaderBar: some View {
        OrbitoaGlassEffectContainer(spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .orbitoaGlassCircle(isInteractive: true)
                .accessibilityLabel("Back")
                .accessibilityHint("Returns to the previous screen")

                Text("Settings")
                    .font(OrbitoaTypography.screenNavTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer()
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, OrbitoaSpacing.xs)
        }
    }

    var activeSheetBinding: Binding<SettingsActiveSheet?> {
        Binding(
            get: { activeViewModel.activeSheet },
            set: { activeViewModel.activeSheet = $0 }
        )
    }

    var signOutAlertBinding: Binding<Bool> {
        Binding(
            get: { activeViewModel.isShowingSignOutConfirmation },
            set: { activeViewModel.isShowingSignOutConfirmation = $0 }
        )
    }

    var deleteAccountAlertBinding: Binding<Bool> {
        Binding(
            get: { activeViewModel.isShowingDeleteAccountConfirmation },
            set: { activeViewModel.isShowingDeleteAccountConfirmation = $0 }
        )
    }

    @ViewBuilder
    var feedbackBanner: some View {
        if let error = activeViewModel.errorMessage, !error.isEmpty {
            SettingsFeedbackBanner(text: error, isError: true)
                .orbitoaAutoDismiss(id: "err-\(error)", after: .seconds(4.5)) {
                    activeViewModel.errorMessage = nil
                }
        } else if let status = activeViewModel.statusMessage, !status.isEmpty {
            SettingsFeedbackBanner(text: status, isError: false)
                .orbitoaAutoDismiss(id: "status-\(status)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }

    var profileSection: some View {
        SettingsProfileSection(
            displayName: profiles.first?.displayName ?? "Orbitoa Friend",
            onEditName: { activeViewModel.activeSheet = .editProfileName },
            onCreateProfile: { handleOpenPro(featureTitle: "Multiple profiles") }
        )
    }

    var externalConnectionsSection: some View {
        SettingsExternalConnectionsSection(
            onOpenCalendars: { onOpenCalendars?() },
            onOpenAppleReminder: { handleOpenPro(featureTitle: "Apple Reminder sync") }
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
            onSelectCalendarLayout: { option in
                activeViewModel.updateCalendarLayout(option, profile: ensureActiveProfile(), in: modelContext)
            },
            onSelectFirstDayOfWeek: { option in
                activeViewModel.updateFirstDayOfWeek(option, profile: ensureActiveProfile(), in: modelContext)
            },
            onOpenNotifications: { activeViewModel.activeSheet = .notificationsSettings },
            onOpenSounds: { activeViewModel.activeSheet = .soundsSettings }
        )
    }

    var accountSubscriptionSection: some View {
        SettingsAccountSubscriptionSection(
            email: profiles.first?.email ?? "",
            isRestoringPurchases: activeViewModel.isRestoringPurchases,
            onRestorePurchase: {
                Task {
                    await activeViewModel.restorePurchases()
                }
            },
            onRedeemOfferCode: { activeViewModel.activeSheet = .redeemOfferCode },
            onChangeEmail: { activeViewModel.activeSheet = .changeEmail },
            onSignOut: { activeViewModel.isShowingSignOutConfirmation = true },
            onDeleteAccount: { activeViewModel.isShowingDeleteAccountConfirmation = true }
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
        case .changeEmail:
            ChangeEmailSheet(initialEmail: profiles.first?.email ?? "") { newEmail in
                activeViewModel.updateEmail(newEmail, profile: ensureActiveProfile(), in: modelContext)
            }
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
        case .redeemOfferCode:
            RedeemOfferCodeSheet { code in
                activeViewModel.redeemOfferCode(code)
            }
        case .proInfo(let featureTitle):
            OrbitoaProInfoSheet(featureTitle: featureTitle)
        }
    }

    func ensureActiveProfile() -> UserProfile {
        if let existing = profiles.first {
            return existing
        }
        let created = UserProfile()
        modelContext.insert(created)
        modelContext.orbitoaSave(operation: "AppSettingsView")
        return created
    }

    func openLegalDocument(_ kind: LegalDocumentKind) {
        if let onOpenLegalDocument {
            onOpenLegalDocument(kind)
        } else {
            onOpenLegal?()
        }
    }

    func handleOpenPro(featureTitle: String) {
        if let onOpenPro {
            onOpenPro()
        } else {
            activeViewModel.activeSheet = .proInfo(featureTitle: featureTitle)
        }
    }

    func handleDeleteAccount() {
        if let onDeleteAccount {
            onDeleteAccount()
        } else {
            _ = activeViewModel.resetDemoWorkspace(in: modelContext)
        }
    }
}
