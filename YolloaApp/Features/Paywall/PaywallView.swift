import SwiftData
import SwiftUI

/// Editorial StoreKit 2 paywall sheet and destination for unlocking Yolloa Pro (UILand Flow #16).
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
            VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                heroCard
                PaywallBenefitsCard()
                plansSection
                feedbackSection
                actionsSection
                legalFooter
            }
            .padding(YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .navigationTitle("Yolloa Pro")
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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack(alignment: .top) {
                YolloaOrbMascotView(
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
                            .foregroundStyle(YolloaColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(YolloaColor.elevatedSurface, in: Circle())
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
                .font(YolloaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(YolloaColor.success)
                .padding(.horizontal, YolloaSpacing.sm)
                .padding(.vertical, 6)
                .background(YolloaColor.elevatedSurface, in: Capsule())
            }

            Text("Unlock Yolloa Pro 💜")
                .font(YolloaTypography.displayTitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)

            Text(
                "Support neurodivergent-friendly visual planning with unlimited AI support, "
                    + "calendar sync, and custom focus rituals."
            )
            .font(YolloaTypography.cardSubtitle)
            .foregroundStyle(YolloaColor.secondaryInk)
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(YolloaSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? YolloaColor.elevatedSurface : YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                .strokeBorder(YolloaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    var plansSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("CHOOSE YOUR PLAN")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)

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
        return VStack(spacing: YolloaSpacing.sm) {
            YolloaPrimaryButton(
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
            .accessibilityHint("Starts purchase for selected Yolloa Pro plan")

            YolloaSecondaryButton(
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
            .accessibilityHint("Checks App Store for previous Yolloa Pro purchases")
        }
    }

    var legalFooter: some View {
        VStack(spacing: YolloaSpacing.xs) {
            Text("Subscriptions renew automatically unless canceled at least 24 hours before renewal.")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.tertiaryInk)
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
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(YolloaColor.periwinkleAccent)
                    .frame(minHeight: 44)
                    .padding(.horizontal, YolloaSpacing.md)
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
