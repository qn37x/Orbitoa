import SwiftData
import SwiftUI

/// Multi-step editorial onboarding coordinator guiding personalization, permissions, Ignition, and auth.
public struct OnboardingFlowView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: OnboardingViewModel
    @State private var persistenceError: String?

    public let profile: UserProfile
    public let onComplete: () -> Void

    public init(
        profile: UserProfile,
        notificationClient: any OnboardingNotificationClient = LiveOnboardingNotificationClient(),
        onComplete: @escaping () -> Void
    ) {
        self.profile = profile
        self.onComplete = onComplete
        _viewModel = State(
            initialValue: OnboardingViewModel(notificationClient: notificationClient)
        )
    }

    public var body: some View {
        VStack(spacing: 0) {
            topProgressBar
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.sm)
                .padding(.bottom, NebliiSpacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                    editorialHeader
                    stepContent
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.xl)
            }

            bottomActionDock
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.vertical, NebliiSpacing.md)
                .background(NebliiColor.canvas)
        }
        .background(NebliiColor.canvas)
        .alert(
            "Couldn't save onboarding",
            isPresented: Binding(
                get: { persistenceError != nil },
                set: { isPresented in
                    if !isPresented {
                        persistenceError = nil
                    }
                }
            )
        ) {
            Button("OK", role: .cancel) {
                persistenceError = nil
            }
        } message: {
            Text(persistenceError ?? "")
        }
    }

    private var topProgressBar: some View {
        HStack(spacing: NebliiSpacing.sm) {
            if viewModel.currentStep.previous != nil {
                Button {
                    transitionStep { viewModel.goBack() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .background(NebliiColor.elevatedSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            } else {
                Spacer()
                    .frame(width: 44, height: 44)
            }

            NebliiProgressTrack(progress: viewModel.progressFraction)

            if viewModel.currentStep.allowsSkip {
                Button {
                    transitionStep { viewModel.skip() }
                } label: {
                    Text("SKIP")
                        .font(NebliiTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .padding(.horizontal, NebliiSpacing.xs)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip onboarding")
            } else {
                Spacer()
                    .frame(width: 44, height: 44)
            }
        }
    }

    private var editorialHeader: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text(viewModel.currentStep.headline)
                .font(NebliiTypography.displayTitle)
                .foregroundStyle(NebliiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(viewModel.currentStep.subtitle)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var stepContent: some View {
        switch viewModel.currentStep {
        case .welcome:
            OnboardingWelcomeStepView()
        case .planningStyle:
            OnboardingPlanningStyleStepView(
                selectedStyle: $viewModel.selectedPlanningStyle
            )
        case .routinePicker:
            OnboardingRoutinePickerStepView(
                chips: viewModel.availableRoutineChips,
                selectedIDs: viewModel.selectedChipIDs,
                onSuggest: { viewModel.suggestRecommendedRoutines() },
                onToggle: { chip in viewModel.toggleChip(chip) }
            )
        case .notifications:
            OnboardingNotificationStepView(
                status: viewModel.notificationStatus,
                errorMessage: viewModel.notificationErrorMessage
            )
        case .streakUnlock:
            OnboardingStreakUnlockStepView(
                hasUnlocked: viewModel.hasUnlockedFirstStreak,
                onUnlock: { viewModel.unlockFirstStreak() }
            )
        case .account:
            AuthAccountView(
                profile: profile,
                showGuestOption: true,
                onAuthenticated: finishOnboarding,
                onContinueAsGuest: finishOnboarding
            )
        }
    }

    @ViewBuilder
    private var bottomActionDock: some View {
        switch viewModel.currentStep {
        case .notifications:
            VStack(spacing: NebliiSpacing.sm) {
                NebliiPrimaryButton(
                    title: viewModel.currentStep.primaryActionTitle,
                    trailingSystemImage: "bell.badge",
                    isEnabled: !viewModel.isRequestingNotifications
                ) {
                    Task {
                        await viewModel.requestNotifications()
                        transitionStep { viewModel.advance() }
                    }
                }

                NebliiSecondaryButton(title: "Not right now") {
                    transitionStep { viewModel.advance() }
                }
                .frame(maxWidth: .infinity)
            }
        case .account:
            if profile.isAuthenticated {
                NebliiPrimaryButton(title: viewModel.currentStep.primaryActionTitle) {
                    finishOnboarding()
                }
            } else {
                EmptyView()
            }
        case .welcome, .planningStyle, .routinePicker, .streakUnlock:
            NebliiPrimaryButton(
                title: viewModel.currentStep.primaryActionTitle,
                isEnabled: viewModel.canAdvanceFromCurrentStep
            ) {
                transitionStep { viewModel.advance() }
            }
        }
    }

    private func transitionStep(_ update: () -> Void) {
        if reduceMotion {
            update()
        } else {
            withAnimation(.snappy(duration: 0.25)) {
                update()
            }
        }
    }

    private func finishOnboarding() {
        do {
            try viewModel.completeOnboarding(in: modelContext, profile: profile)
            onComplete()
        } catch {
            persistenceError = "We couldn't save your onboarding setup. Please try again."
        }
    }
}
