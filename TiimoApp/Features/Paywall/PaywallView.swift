import SwiftData
import SwiftUI

/// Editorial StoreKit 2 paywall sheet and destination for unlocking Tiimo Pro (UILand Flow #16).
public struct PaywallView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel: PaywallViewModel?
    @State private var isShowingLegalSheet = false
    private let injectedViewModel: PaywallViewModel?
    public let onOpenLegal: (() -> Void)?
    public let onDismiss: (() -> Void)?

    public init(
        viewModel: PaywallViewModel? = nil,
        onOpenLegal: (() -> Void)? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.onOpenLegal = onOpenLegal
        self.onDismiss = onDismiss
        _fallbackViewModel = State(initialValue: viewModel == nil ? PaywallViewModel() : nil)
    }

    private var activeViewModel: PaywallViewModel {
        if let injectedViewModel {
            return injectedViewModel
        }
        if let fallbackViewModel {
            return fallbackViewModel
        }
        return PaywallViewModel()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                heroCard
                PaywallBenefitsCard()
                plansSection
                feedbackSection
                actionsSection
                legalFooter
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .navigationTitle("Tiimo Pro")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await activeViewModel.loadPlans(profile: profiles.first, context: modelContext)
        }
        .sheet(isPresented: $isShowingLegalSheet) {
            NavigationStack {
                LegalPrivacyView()
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") {
                                isShowingLegalSheet = false
                            }
                        }
                    }
            }
        }
    }
}

private extension PaywallView {
    var heroCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            HStack(alignment: .top) {
                TiimoOrbMascotView(
                    mood: activeViewModel.activeTier.isPro ? .happy : .waving,
                    size: 64
                )

                Spacer()

                if onDismiss != nil {
                    Button {
                        onDismiss?()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(TiimoColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(TiimoColor.elevatedSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close paywall")
                }
            }

            if activeViewModel.activeTier.isPro {
                Label(
                    "Active: \(activeViewModel.activeTier.displayName)",
                    systemImage: "checkmark.seal.fill"
                )
                .font(TiimoTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(TiimoColor.success)
                .padding(.horizontal, TiimoSpacing.sm)
                .padding(.vertical, 6)
                .background(TiimoColor.elevatedSurface, in: Capsule())
            }

            Text("Unlock Tiimo Pro 💜")
                .font(TiimoTypography.displayTitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(
                "Support neurodivergent-friendly visual planning with unlimited AI support, "
                    + "calendar sync, and custom focus rituals."
            )
            .font(TiimoTypography.cardSubtitle)
            .foregroundStyle(TiimoColor.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(TiimoSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? TiimoColor.elevatedSurface : TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                .strokeBorder(TiimoColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    var plansSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack {
                Text("CHOOSE YOUR PLAN")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)

                Spacer()

                if activeViewModel.isLoadingPlans {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel("Loading plans")
                }
            }

            ForEach(activeViewModel.plans) { plan in
                PaywallPlanCardView(
                    plan: plan,
                    isSelected: activeViewModel.selectedTier == plan.tier,
                    isActivePlan: activeViewModel.activeTier == plan.tier
                ) {
                    selectPlan(plan.tier)
                }
            }
        }
    }

    @ViewBuilder
    var feedbackSection: some View {
        if let error = activeViewModel.errorMessage, !error.isEmpty {
            PaywallFeedbackBanner(text: error, isError: true)
        } else if let status = activeViewModel.statusMessage, !status.isEmpty {
            PaywallFeedbackBanner(text: status, isError: false)
        }
    }

    var actionsSection: some View {
        let isAlreadyActive = activeViewModel.activeTier == activeViewModel.selectedTier
            && activeViewModel.activeTier.isPro
        return VStack(spacing: TiimoSpacing.sm) {
            TiimoPrimaryButton(
                title: activeViewModel.primaryButtonTitle,
                trailingSystemImage: isAlreadyActive ? "checkmark.circle.fill" : "sparkles",
                isEnabled: !activeViewModel.isProcessing && !isAlreadyActive
            ) {
                Task {
                    await activeViewModel.purchaseSelectedPlan(
                        profile: profiles.first,
                        context: modelContext
                    )
                }
            }
            .accessibilityHint("Starts purchase for selected Tiimo Pro plan")

            TiimoSecondaryButton(
                title: "Restore Purchases",
                leadingSystemImage: "arrow.clockwise"
            ) {
                Task {
                    await activeViewModel.restorePurchases(
                        profile: profiles.first,
                        context: modelContext
                    )
                }
            }
            .disabled(activeViewModel.isProcessing)
            .frame(maxWidth: .infinity)
            .accessibilityHint("Checks App Store for previous Tiimo Pro purchases")
        }
    }

    var legalFooter: some View {
        VStack(spacing: TiimoSpacing.xs) {
            Text("Subscriptions renew automatically unless canceled at least 24 hours before renewal.")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.tertiaryInk)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)

            Button {
                if let onOpenLegal {
                    onOpenLegal()
                } else {
                    isShowingLegalSheet = true
                }
            } label: {
                Text("Terms of Service & Privacy Policy")
                    .font(TiimoTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(TiimoColor.periwinkleAccent)
                    .frame(minHeight: 44)
                    .padding(.horizontal, TiimoSpacing.md)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Terms of Service and Privacy Policy")
        }
    }

    func selectPlan(_ tier: SubscriptionTier) {
        if reduceMotion {
            activeViewModel.selectTier(tier)
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                activeViewModel.selectTier(tier)
            }
        }
    }
}
