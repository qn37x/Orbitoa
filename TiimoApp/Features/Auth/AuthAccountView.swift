import AuthenticationServices
import SwiftData
import SwiftUI

/// Account sign-in, session management, and destructive reset view.
public struct AuthAccountView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @State private var viewModel: AuthViewModel

    public let profile: UserProfile
    public let showGuestOption: Bool
    public let onAuthenticated: (() -> Void)?
    public let onContinueAsGuest: (() -> Void)?
    public let onAccountDeleted: (() -> Void)?

    public init(
        profile: UserProfile,
        showGuestOption: Bool = false,
        viewModel: AuthViewModel = AuthViewModel(),
        onAuthenticated: (() -> Void)? = nil,
        onContinueAsGuest: (() -> Void)? = nil,
        onAccountDeleted: (() -> Void)? = nil
    ) {
        self.profile = profile
        self.showGuestOption = showGuestOption
        _viewModel = State(initialValue: viewModel)
        self.onAuthenticated = onAuthenticated
        self.onContinueAsGuest = onContinueAsGuest
        self.onAccountDeleted = onAccountDeleted
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                if profile.isAuthenticated {
                    AuthSignedInProfileCard(profile: profile) {
                        viewModel.isShowingSignOutConfirmation = true
                    }
                } else {
                    signInMethodsSection
                }

                if let errorMessage = viewModel.errorMessage {
                    AuthFeedbackBanner(text: errorMessage, isError: true)
                } else if let statusMessage = viewModel.statusMessage {
                    AuthFeedbackBanner(text: statusMessage, isError: false)
                }

                if !showGuestOption || profile.isAuthenticated {
                    destructiveAccountSection
                }
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas)
        .alert("Sign out?", isPresented: $viewModel.isShowingSignOutConfirmation) {
            Button("Sign out", role: .destructive) {
                viewModel.signOut(profile: profile, context: modelContext)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your local tasks and routines stay safely on this device.")
        }
        .alert("Delete account?", isPresented: $viewModel.isShowingDeleteConfirmation) {
            Button("Delete everything", role: .destructive) {
                performAccountDeletion()
            }
            Button("Keep my data", role: .cancel) {}
        } message: {
            Text("This permanently erases your local profile, tasks, routines, and trophy progress.")
        }
    }

    private var signInMethodsSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            SignInWithAppleButton(.signIn) { request in
                request.requestedScopes = [.fullName, .email]
            } onCompletion: { result in
                viewModel.signInWithAppleResult(result, profile: profile, context: modelContext)
                if profile.isAuthenticated {
                    onAuthenticated?()
                }
            }
            .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
            .frame(height: 54)
            .clipShape(Capsule())
            .accessibilityLabel("Sign in with Apple")

            dividerLabel

            AuthEmailSignInCard(
                emailInput: $viewModel.emailInput,
                passwordInput: $viewModel.passwordInput
            ) {
                let signedIn = viewModel.signInWithEmail(
                    email: viewModel.emailInput,
                    password: viewModel.passwordInput,
                    profile: profile,
                    context: modelContext
                )
                if signedIn {
                    onAuthenticated?()
                }
            }

            if showGuestOption {
                TiimoSecondaryButton(
                    title: "Continue as guest",
                    leadingSystemImage: "person.crop.circle"
                ) {
                    viewModel.continueAsGuest(profile: profile, context: modelContext)
                    onContinueAsGuest?()
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }
        }
    }

    private var dividerLabel: some View {
        HStack(spacing: TiimoSpacing.sm) {
            Rectangle()
                .fill(TiimoColor.divider)
                .frame(height: 1)

            Text("or use email")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.tertiaryInk)

            Rectangle()
                .fill(TiimoColor.divider)
                .frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private var destructiveAccountSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Danger zone")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.tertiaryInk)

            Button(role: .destructive) {
                viewModel.isShowingDeleteConfirmation = true
            } label: {
                HStack(spacing: TiimoSpacing.xs) {
                    Image(systemName: "trash")
                        .accessibilityHidden(true)
                    Text("Delete account & local data")
                        .font(TiimoTypography.ctaLabel)
                }
                .foregroundStyle(TiimoColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    TiimoColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.md, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: TiimoRadius.md, style: .continuous)
                        .strokeBorder(TiimoColor.destructive.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Delete account and local data")
            .accessibilityHint("Permanently erases your profile, tasks, and routines")
        }
    }

    private func performAccountDeletion() {
        do {
            try viewModel.deleteAccount(profile: profile, context: modelContext)
            onAccountDeleted?()
        } catch {
            viewModel.isShowingDeleteConfirmation = false
        }
    }
}

private struct AuthSignedInProfileCard: View {
    let profile: UserProfile
    let onTapSignOut: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            HStack(spacing: TiimoSpacing.md) {
                TiimoOrbMascotView(mood: .happy, size: 52)

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    Text(profile.displayName)
                        .font(TiimoTypography.editorialHeadline)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text(profile.email.isEmpty ? "Private Apple relay" : profile.email)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                Spacer(minLength: TiimoSpacing.xs)
            }

            HStack(spacing: TiimoSpacing.xs) {
                Label(
                    profile.authProvider == "apple" ? "Apple ID" : "Email",
                    systemImage: "checkmark.shield.fill"
                )
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.sm)
                .padding(.vertical, TiimoSpacing.xxs)
                .background(TiimoColor.lavenderSurface, in: Capsule())

                Label("\(profile.currentStreakDays)d streak", systemImage: "flame.fill")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .padding(.horizontal, TiimoSpacing.sm)
                    .padding(.vertical, TiimoSpacing.xxs)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
            }

            TiimoSecondaryButton(
                title: "Sign out",
                leadingSystemImage: "rectangle.portrait.and.arrow.right",
                action: onTapSignOut
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(TiimoSpacing.lg)
        .tiimoCardStyle()
    }
}

private struct AuthEmailSignInCard: View {
    @Binding var emailInput: String
    @Binding var passwordInput: String
    let onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("Email sign-in")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            TextField("name@domain.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.emailAddress)
                .padding(TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                        .strokeBorder(TiimoColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Email address")

            SecureField("Password (8+ characters)", text: $passwordInput)
                .textContentType(.password)
                .padding(TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    TiimoColor.canvas,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                        .strokeBorder(TiimoColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Password")

            TiimoPrimaryButton(title: "Sign in with email", action: onSubmit)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }
}

private struct AuthFeedbackBanner: View {
    let text: String
    let isError: Bool

    var body: some View {
        let accent = isError ? TiimoColor.destructive : TiimoColor.success
        let icon = isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill"
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(text)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
        }
        .padding(TiimoSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
