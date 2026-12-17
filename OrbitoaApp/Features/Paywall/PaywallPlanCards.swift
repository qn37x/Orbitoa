import SwiftUI

/// Card listing core features included with Orbitoa Pro.
public struct PaywallBenefitsCard: View {
    public let benefits: [PaywallBenefit]

    public init(benefits: [PaywallBenefit] = PaywallBenefit.defaultBenefits) {
        self.benefits = benefits
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            Text("Everything inside Orbitoa Pro")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            ForEach(benefits) { benefit in
                HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
                    OrbitoaIconBadge(
                        icon: benefit.emoji,
                        color: benefit.badgeColor,
                        size: 38
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(benefit.title)
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(OrbitoaColor.primaryInk)

                        Text(benefit.subtitle)
                            .font(OrbitoaTypography.cardSubtitle)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle()
    }
}

/// Selectable subscription plan card for Monthly, Annual, or Lifetime Pro options.
public struct PaywallPlanCardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let plan: PaywallPlanOption
    public let isSelected: Bool
    public let isActivePlan: Bool
    public let onSelect: () -> Void

    public init(
        plan: PaywallPlanOption,
        isSelected: Bool,
        isActivePlan: Bool,
        onSelect: @escaping () -> Void
    ) {
        self.plan = plan
        self.isSelected = isSelected
        self.isActivePlan = isActivePlan
        self.onSelect = onSelect
    }

    public var body: some View {
        Button {
            if reduceMotion {
                onSelect()
            } else {
                withAnimation(.snappy(duration: 0.2)) {
                    onSelect()
                }
            }
        } label: {
            HStack(alignment: .center, spacing: OrbitoaSpacing.md) {
                selectionIndicator

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    HStack(spacing: OrbitoaSpacing.xs) {
                        Text(plan.title)
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(OrbitoaColor.primaryInk)

                        if let badgeText = plan.badgeText, !badgeText.isEmpty {
                            Text(badgeText)
                                .font(OrbitoaTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(OrbitoaColor.invertedInk)
                                .padding(.horizontal, OrbitoaSpacing.xs)
                                .padding(.vertical, 3)
                                .background(OrbitoaColor.periwinkleAccent, in: Capsule())
                        }

                        if isActivePlan {
                            Text("Active")
                                .font(OrbitoaTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(OrbitoaColor.success)
                                .padding(.horizontal, OrbitoaSpacing.xs)
                                .padding(.vertical, 3)
                                .background(OrbitoaColor.success.opacity(0.14), in: Capsule())
                        }
                    }

                    Text(plan.trialDescription ?? plan.subtitle)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(plan.displayPrice)
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(plan.periodLabel)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }
            .padding(OrbitoaSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .fill(isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(plan.title), \(plan.displayPrice) \(plan.periodLabel)")
        .accessibilityValue(isActivePlan ? "Active plan" : (isSelected ? "Selected" : "Not selected"))
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Double tap to select \(plan.title) plan")
    }

    private var selectionIndicator: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.tertiaryInk,
                    lineWidth: 2
                )
                .frame(width: 22, height: 22)

            if isSelected {
                Circle()
                    .fill(OrbitoaColor.periwinkleAccent)
                    .frame(width: 12, height: 12)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Feedback banner for purchase, restore, or validation updates.
public struct PaywallFeedbackBanner: View {
    public let text: String
    public let isError: Bool

    public init(text: String, isError: Bool) {
        self.text = text
        self.isError = isError
    }

    public var body: some View {
        let accent = isError ? OrbitoaColor.destructive : OrbitoaColor.success
        let icon = isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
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
