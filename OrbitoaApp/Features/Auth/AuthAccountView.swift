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
        viewModel: AuthViewModel? = nil,
        onAuthenticated: (() -> Void)? = nil,
        onContinueAsGuest: (() -> Void)? = nil,
        onAccountDeleted: (() -> Void)? = nil
    ) {
        self.profile = profile
        self.showGuestOption = showGuestOption
        _viewModel = State(initialValue: viewModel ?? AuthViewModel())
        self.onAuthenticated = onAuthenticated
        self.onContinueAsGuest = onContinueAsGuest
        self.onAccountDeleted = onAccountDeleted
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                if profile.isAuthenticated {
                    AuthSignedInProfileCard(profile: profile) {
                        viewModel.isShowingSignOutConfirmation = true
                    }
                } else {
                    signInMethodsSection
                }

                if let errorMessage = viewModel.errorMessage {
                    AuthFeedbackBanner(text: errorMessage, isError: true)
                        .orbitoaAutoDismiss(id: "err-\(errorMessage)", after: .seconds(4.5)) {
                            viewModel.clearFeedback()
                        }
                } else if let statusMessage = viewModel.statusMessage {
                    AuthFeedbackBanner(text: statusMessage, isError: false)
                        .orbitoaAutoDismiss(id: "status-\(statusMessage)", after: .seconds(3.5)) {
                            viewModel.clearFeedback()
                        }
                }

                if !showGuestOption || profile.isAuthenticated {
                    destructiveAccountSection
                }
            }
            .padding(OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas)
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
            Text("This permanently erases your local profile, tasks, routines, and progress.")
        }
    }

    private var signInMethodsSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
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
                OrbitoaSecondaryButton(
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
        HStack(spacing: OrbitoaSpacing.sm) {
            Rectangle()
                .fill(OrbitoaColor.divider)
                .frame(height: 1)

            Text("or use email")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.tertiaryInk)

            Rectangle()
                .fill(OrbitoaColor.divider)
                .frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private var destructiveAccountSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text("Danger zone")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.tertiaryInk)

            Button(role: .destructive) {
                viewModel.isShowingDeleteConfirmation = true
            } label: {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Image(systemName: "trash")
                        .accessibilityHidden(true)
                    Text("Delete account & local data")
                        .font(OrbitoaTypography.ctaLabel)
                }
                .foregroundStyle(OrbitoaColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    OrbitoaColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                        .strokeBorder(OrbitoaColor.destructive.opacity(0.35), lineWidth: 1)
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: .happy, size: 52)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(profile.displayName)
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(profile.email.isEmpty ? "Private Apple relay" : profile.email)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer(minLength: OrbitoaSpacing.xs)
            }

            HStack(spacing: OrbitoaSpacing.xs) {
                Label(
                    profile.authProvider == "apple" ? "Apple ID" : "Email",
                    systemImage: "checkmark.shield.fill"
                )
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .padding(.vertical, OrbitoaSpacing.xxs)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())

                Label("\(profile.currentStreakDays)d streak", systemImage: "flame.fill")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .padding(.vertical, OrbitoaSpacing.xxs)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }

            OrbitoaSecondaryButton(
                title: "Sign out",
                leadingSystemImage: "rectangle.portrait.and.arrow.right",
                action: onTapSignOut
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(OrbitoaSpacing.lg)
        .orbitoaCardStyle()
    }
}

private struct AuthEmailSignInCard: View {
    @Binding var emailInput: String
    @Binding var passwordInput: String
    let onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("Email sign-in")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            TextField("name@domain.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.emailAddress)
                .padding(OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Email address")

            SecureField("Password (8+ characters)", text: $passwordInput)
                .textContentType(.password)
                .padding(OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Password")

            OrbitoaPrimaryButton(title: "Sign in with email", action: onSubmit)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }
}

private struct AuthFeedbackBanner: View {
    let text: String
    let isError: Bool

    var body: some View {
        let accent = isError ? OrbitoaColor.destructive : OrbitoaColor.success
        let icon = isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill"
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(text)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
        }
        .padding(OrbitoaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
