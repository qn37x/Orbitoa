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
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.sm)
                .padding(.bottom, LiviiSpacing.md)

            ScrollView {
                VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                    editorialHeader
                    stepContent
                }
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, 18)
                .padding(.bottom, 44)
            }
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [LiviiColor.canvas, LiviiColor.canvas.opacity(0)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 18)
                .allowsHitTesting(false)
            }
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [LiviiColor.canvas.opacity(0), LiviiColor.canvas],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 24)
                .allowsHitTesting(false)
            }

            bottomActionDock
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.vertical, LiviiSpacing.md)
                .background(LiviiColor.canvas)
        }
        .background(LiviiColor.canvas)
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
        HStack(spacing: LiviiSpacing.sm) {
            if viewModel.currentStep.previous != nil {
                Button {
                    transitionStep { viewModel.goBack() }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(LiviiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .background(LiviiColor.elevatedSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            } else {
                Spacer()
                    .frame(width: 44, height: 44)
            }

            LiviiProgressTrack(progress: viewModel.progressFraction)

            if viewModel.currentStep.allowsSkip {
                Button {
                    transitionStep { viewModel.skip() }
                } label: {
                    Text("SKIP")
                        .font(LiviiTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(LiviiColor.secondaryInk)
                        .padding(.horizontal, LiviiSpacing.xs)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Skip onboarding")
                .accessibilityIdentifier("onboarding.skip")
            } else {
                Spacer()
                    .frame(width: 44, height: 44)
            }
        }
    }

    private var editorialHeader: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Text(viewModel.currentStep.headline)
                .font(LiviiTypography.displayTitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(viewModel.currentStep.subtitle)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.secondaryInk)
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
        case .localName:
            OnboardingLocalNameStepView(preferredName: $viewModel.preferredDisplayName)
        }
    }

    @ViewBuilder
    private var bottomActionDock: some View {
        switch viewModel.currentStep {
        case .notifications:
            VStack(spacing: LiviiSpacing.sm) {
                LiviiPrimaryButton(
                    title: viewModel.currentStep.primaryActionTitle,
                    trailingSystemImage: "bell.badge",
                    isEnabled: !viewModel.isRequestingNotifications
                ) {
                    Task {
                        await viewModel.requestNotifications()
                        transitionStep { viewModel.advance() }
                    }
                }

                LiviiSecondaryButton(title: "Not right now") {
                    transitionStep { viewModel.advance() }
                }
                .frame(maxWidth: .infinity)
            }
        case .localName:
            LiviiPrimaryButton(title: viewModel.currentStep.primaryActionTitle) {
                finishOnboarding()
            }
            .accessibilityIdentifier("onboarding.finish")
        case .welcome, .planningStyle, .routinePicker, .streakUnlock:
            LiviiPrimaryButton(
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
