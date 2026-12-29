import SwiftUI

/// Native iOS 26 Liquid Glass lifetime paywall for Livii using `#000000`/`#141414` and `#FFF8E7` (`#111111` ink).
@MainActor
public struct LiviiPaywallView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss

    private let storeManager: LiviiStoreManager
    private let onDismiss: (() -> Void)?
    @State private var selectedProductID: LiviiProductID

    private static let darkCanvas = LiviiColor.hex("#000000")
    private static let darkCard = LiviiColor.hex("#141414")
    private static let darkElevated = LiviiColor.hex("#1F1F1F")
    private static let accentFill = LiviiColor.cosmicLatte
    private static let accentInk = LiviiColor.cosmicLatteInk

    public init(
        storeManager: LiviiStoreManager,
        onDismiss: (() -> Void)? = nil
    ) {
        self.storeManager = storeManager
        self.onDismiss = onDismiss
        let defaultID = storeManager.activePhase.activeProductIDs.first ?? .launchWeek
        _selectedProductID = State(initialValue: defaultID)
    }

    public var body: some View {
        ZStack {
            Self.darkCanvas.ignoresSafeArea()
            ambientGlow

            ScrollView(showsIndicators: false) {
                VStack(spacing: LiviiSpacing.lg) {
                    headerBar
                    heroSection
                    benefitsCard
                    productOptionsSection
                    feedbackSection
                    ctaSection
                    footerSection
                }
                .padding(.horizontal, LiviiSpacing.lg)
                .padding(.top, LiviiSpacing.md)
                .padding(.bottom, LiviiSpacing.xl)
            }
        }
        .preferredColorScheme(.dark)
        .task {
            if storeManager.products.isEmpty {
                await storeManager.loadProducts()
            }
            syncDefaultSelection()
        }
        .onChange(of: storeManager.hasLifetimeAccess) { _, unlocked in
            if unlocked {
                closePaywall()
            }
        }
    }
}

private extension LiviiPaywallView {
    var activeProducts: [LiviiStoreProduct] {
        storeManager.activePaywallProducts
    }

    var selectedProduct: LiviiStoreProduct? {
        activeProducts.first { $0.id == selectedProductID } ?? activeProducts.first
    }

    var heroHeadline: String {
        storeManager.hasTrialExpired
            ? "Your 7-day free trial has ended"
            : "Keep planning calmly with Livii"
    }

    var heroSubtitle: String {
        if storeManager.hasTrialExpired {
            return "You can keep using Livii with limited features, or unlock unlimited private AI "
                + "and full access forever with a single one-time purchase."
        }
        if storeManager.isInFreeTrial {
            let days = storeManager.trialDaysRemaining
            let unit = days == 1 ? "day" : "days"
            return "You have \(days) \(unit) left in your unlimited free trial. "
                + "Unlock Livii forever anytime with a single one-time purchase."
        }
        return "Unlock unlimited private, offline planning with Livii with a single one-time purchase."
    }

    var ambientGlow: some View {
        RadialGradient(
            colors: [Self.accentFill.opacity(0.09), Self.accentFill.opacity(0.02), .clear],
            center: .top,
            startRadius: 16,
            endRadius: 380
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    var headerBar: some View {
        HStack {
            Text("LIVII LIFETIME")
                .font(LiviiTypography.mono(size: 11, weight: .semibold, relativeTo: .caption2))
                .tracking(1.1)
                .foregroundStyle(Self.accentFill)
                .padding(.horizontal, LiviiSpacing.sm)
                .padding(.vertical, 6)
                .background(Self.darkCard, in: Capsule())
                .overlay(Capsule().strokeBorder(Self.accentFill.opacity(0.24), lineWidth: 1))

            Spacer()

            Button {
                closePaywall()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .frame(width: 40, height: 40)
                    .contentShape(Circle())
                    .background(reduceTransparency ? Self.darkElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }

    var heroSection: some View {
        VStack(spacing: LiviiSpacing.sm) {
            LiviiOrbMascotView(mood: .happy, size: 84)

            Text(heroHeadline)
                .font(LiviiTypography.sheetHeadline)
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.center)

            Text(heroSubtitle)
                .font(LiviiTypography.bodyRegular)
                .foregroundStyle(Color.white.opacity(0.74))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var benefitsCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            benefitRow(icon: "sparkles", text: "Unlimited conversations, voice check-ins, and plans with Livii")
            benefitRow(icon: "airplane", text: "100% private and offline—works seamlessly in Airplane Mode")
            benefitRow(icon: "infinity", text: "Pay once, own forever—zero recurring subscriptions")
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? Self.darkCard : Self.darkCard.opacity(0.78),
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
        .glassEffect(
            reduceTransparency ? .identity : .regular,
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
        )
    }

    func benefitRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: LiviiSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Self.accentFill)
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)

            Text(text)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(Color.white.opacity(0.90))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    var productOptionsSection: some View {
        if storeManager.isLoadingProducts && activeProducts.isEmpty {
            HStack(spacing: LiviiSpacing.sm) {
                ProgressView()
                    .tint(Self.accentFill)
                Text("Loading App Store options…")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(Color.white.opacity(0.75))
            }
            .frame(maxWidth: .infinity)
            .padding(LiviiSpacing.lg)
            .background(Self.darkCard, in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous))
        } else if activeProducts.isEmpty {
            VStack(spacing: LiviiSpacing.sm) {
                Text("App Store pricing is unavailable offline.")
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(Color.white)
                Button("Try Again") {
                    Task {
                        await storeManager.loadProducts()
                        syncDefaultSelection()
                    }
                }
                .font(LiviiTypography.chipLabel)
                .foregroundStyle(Self.accentFill)
            }
            .frame(maxWidth: .infinity)
            .padding(LiviiSpacing.lg)
            .background(Self.darkCard, in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous))
        } else {
            VStack(spacing: LiviiSpacing.sm) {
                ForEach(activeProducts) { product in
                    productRow(product)
                }
            }
        }
    }

    func productRow(_ product: LiviiStoreProduct) -> some View {
        let isSelected = selectedProduct?.id == product.id
        let shape = RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)

        return Button {
            selectedProductID = product.id
            LiviiHaptics.selection()
        } label: {
            HStack(alignment: .top, spacing: LiviiSpacing.sm) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(product.id.badgeTitle)
                        .font(LiviiTypography.microLabel)
                        .tracking(0.8)
                        .foregroundStyle(isSelected ? Self.accentFill : Color.white.opacity(0.60))

                    Text(product.displayName)
                        .font(LiviiTypography.modalNavTitle)
                        .foregroundStyle(Color.white)

                    Text(product.id.subtitle)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(Color.white.opacity(0.70))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: LiviiSpacing.sm)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(product.displayPrice)
                        .font(LiviiTypography.editorialHeadline)
                        .foregroundStyle(Self.accentFill)

                    Text("One-time")
                        .font(LiviiTypography.microLabel)
                        .foregroundStyle(Color.white.opacity(0.55))
                }
            }
            .padding(LiviiSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isSelected ? Self.darkElevated : Self.darkCard, in: shape)
            .overlay(
                shape.strokeBorder(
                    isSelected ? Self.accentFill : Color.white.opacity(0.12),
                    lineWidth: isSelected ? 1.5 : 1
                )
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    @ViewBuilder
    var feedbackSection: some View {
        if let error = storeManager.errorMessage, !error.isEmpty {
            Text(error)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.destructive)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        } else if let status = storeManager.statusMessage, !status.isEmpty {
            Text(status)
                .font(LiviiTypography.caption)
                .foregroundStyle(Self.accentFill)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var ctaSection: some View {
        Button {
            guard let target = selectedProduct else { return }
            Task {
                _ = await storeManager.purchase(target.id)
            }
        } label: {
            HStack(spacing: LiviiSpacing.xs) {
                if storeManager.isPurchasing {
                    ProgressView()
                        .tint(Self.accentInk)
                }
                Text(ctaLabel)
                    .font(LiviiTypography.ctaLabel)
                    .foregroundStyle(Self.accentInk)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 54)
            .background(Self.accentFill, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(selectedProduct == nil || storeManager.isPurchasing || storeManager.isRestoring)
        .opacity(selectedProduct == nil ? 0.55 : 1)
    }

    var ctaLabel: String {
        guard let selectedProduct else { return "Continue" }
        return "Unlock Livii · \(selectedProduct.displayPrice)"
    }

    var footerSection: some View {
        VStack(spacing: LiviiSpacing.sm) {
            Button {
                Task {
                    _ = await storeManager.restorePurchases()
                }
            } label: {
                HStack(spacing: 6) {
                    if storeManager.isRestoring {
                        ProgressView()
                            .controlSize(.small)
                            .tint(Self.accentFill)
                    }
                    Text("Restore Purchases")
                        .font(LiviiTypography.chipLabel)
                        .foregroundStyle(Self.accentFill)
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(storeManager.isPurchasing || storeManager.isRestoring)

            if storeManager.hasTrialExpired {
                Button {
                    closePaywall()
                } label: {
                    Text("Continue with limited features")
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(Color.white.opacity(0.72))
                        .frame(minHeight: 40)
                }
                .buttonStyle(.plain)
            }

            Text("One-time non-consumable purchase billed through your Apple Account. No renewal.")
                .font(LiviiTypography.microLabel)
                .foregroundStyle(Color.white.opacity(0.50))
                .multilineTextAlignment(.center)
        }
    }

    func syncDefaultSelection() {
        if let first = activeProducts.first, !activeProducts.contains(where: { $0.id == selectedProductID }) {
            selectedProductID = first.id
        }
    }

    func closePaywall() {
        if let onDismiss {
            onDismiss()
        } else {
            dismiss()
        }
    }
}

#Preview("Paywall Dark") {
    LiviiPaywallView(storeManager: LiviiStoreManager())
        .preferredColorScheme(.dark)
}

#Preview("Paywall Light Context") {
    LiviiPaywallView(storeManager: LiviiStoreManager())
        .preferredColorScheme(.light)
}
