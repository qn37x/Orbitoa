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
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                if profile.isAuthenticated {
                    AuthSignedInProfileCard(profile: profile) {
                        viewModel.isShowingSignOutConfirmation = true
                    }
                } else {
                    signInMethodsSection
                }

                if let errorMessage = viewModel.errorMessage {
                    AuthFeedbackBanner(text: errorMessage, isError: true)
                        .nebliiAutoDismiss(id: "err-\(errorMessage)", after: .seconds(4.5)) {
                            viewModel.clearFeedback()
                        }
                } else if let statusMessage = viewModel.statusMessage {
                    AuthFeedbackBanner(text: statusMessage, isError: false)
                        .nebliiAutoDismiss(id: "status-\(statusMessage)", after: .seconds(3.5)) {
                            viewModel.clearFeedback()
                        }
                }

                if !showGuestOption || profile.isAuthenticated {
                    destructiveAccountSection
                }
            }
            .padding(NebliiSpacing.md)
        }
        .background(NebliiColor.canvas)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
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
                NebliiSecondaryButton(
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
        HStack(spacing: NebliiSpacing.sm) {
            Rectangle()
                .fill(NebliiColor.divider)
                .frame(height: 1)

            Text("or use email")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.tertiaryInk)

            Rectangle()
                .fill(NebliiColor.divider)
                .frame(height: 1)
        }
        .accessibilityHidden(true)
    }

    private var destructiveAccountSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Danger zone")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.tertiaryInk)

            Button(role: .destructive) {
                viewModel.isShowingDeleteConfirmation = true
            } label: {
                HStack(spacing: NebliiSpacing.xs) {
                    Image(systemName: "trash")
                        .accessibilityHidden(true)
                    Text("Delete account & local data")
                        .font(NebliiTypography.ctaLabel)
                }
                .foregroundStyle(NebliiColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    NebliiColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                        .strokeBorder(NebliiColor.destructive.opacity(0.35), lineWidth: 1)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(mood: .happy, size: 52)

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text(profile.displayName)
                        .font(NebliiTypography.editorialHeadline)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(profile.email.isEmpty ? "Private Apple relay" : profile.email)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer(minLength: NebliiSpacing.xs)
            }

            HStack(spacing: NebliiSpacing.xs) {
                Label(
                    profile.authProvider == "apple" ? "Apple ID" : "Email",
                    systemImage: "checkmark.shield.fill"
                )
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.sm)
                .padding(.vertical, NebliiSpacing.xxs)
                .background(NebliiColor.lavenderSurface, in: Capsule())

                Label("\(profile.currentStreakDays)d streak", systemImage: "flame.fill")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .padding(.horizontal, NebliiSpacing.sm)
                    .padding(.vertical, NebliiSpacing.xxs)
                    .background(NebliiColor.lavenderSurface, in: Capsule())
            }

            NebliiSecondaryButton(
                title: "Sign out",
                leadingSystemImage: "rectangle.portrait.and.arrow.right",
                action: onTapSignOut
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(NebliiSpacing.lg)
        .nebliiCardStyle()
    }
}

private struct AuthEmailSignInCard: View {
    @Binding var emailInput: String
    @Binding var passwordInput: String
    let onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("Email sign-in")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            TextField("name@domain.com", text: $emailInput)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textContentType(.emailAddress)
                .padding(NebliiSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    NebliiColor.canvas,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Email address")

            SecureField("Password (8+ characters)", text: $passwordInput)
                .textContentType(.password)
                .padding(NebliiSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    NebliiColor.canvas,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                        .strokeBorder(NebliiColor.divider, lineWidth: 1)
                )
                .accessibilityLabel("Password")

            NebliiPrimaryButton(title: "Sign in with email", action: onSubmit)
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }
}

private struct AuthFeedbackBanner: View {
    let text: String
    let isError: Bool

    var body: some View {
        let accent = isError ? NebliiColor.destructive : NebliiColor.success
        let icon = isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill"
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(text)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
        }
        .padding(NebliiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
