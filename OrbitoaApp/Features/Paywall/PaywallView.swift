import SwiftData
import SwiftUI

/// Editorial StoreKit 2 paywall sheet and destination for unlocking Orbitoa Pro (UILand Flow #16).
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
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                heroCard
                PaywallBenefitsCard()
                plansSection
                feedbackSection
                actionsSection
                legalFooter
            }
            .padding(OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle("Orbitoa Pro")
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
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack(alignment: .top) {
                OrbitoaOrbMascotView(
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
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(OrbitoaColor.elevatedSurface, in: Circle())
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
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(OrbitoaColor.success)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .padding(.vertical, 6)
                .background(OrbitoaColor.elevatedSurface, in: Capsule())
            }

            Text("Unlock Orbitoa Pro 💜")
                .font(OrbitoaTypography.displayTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(
                "Support neurodivergent-friendly visual planning with unlimited AI support, "
                    + "calendar sync, and custom focus rituals."
            )
            .font(OrbitoaTypography.cardSubtitle)
            .foregroundStyle(OrbitoaColor.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(OrbitoaSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? OrbitoaColor.elevatedSurface : OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                .strokeBorder(OrbitoaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    var plansSection: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("CHOOSE YOUR PLAN")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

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
        return VStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaPrimaryButton(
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
            .accessibilityHint("Starts purchase for selected Orbitoa Pro plan")

            OrbitoaSecondaryButton(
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
            .accessibilityHint("Checks App Store for previous Orbitoa Pro purchases")
        }
    }

    var legalFooter: some View {
        VStack(spacing: OrbitoaSpacing.xs) {
            Text("Subscriptions renew automatically unless canceled at least 24 hours before renewal.")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.tertiaryInk)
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
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .frame(minHeight: 44)
                    .padding(.horizontal, OrbitoaSpacing.md)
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
