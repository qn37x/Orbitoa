import SwiftUI

/// Card listing core features included with Yolloa Pro.
public struct PaywallBenefitsCard: View {
    public let benefits: [PaywallBenefit]

    public init(benefits: [PaywallBenefit] = PaywallBenefit.defaultBenefits) {
        self.benefits = benefits
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            Text("Everything inside Yolloa Pro")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            ForEach(benefits) { benefit in
                HStack(alignment: .top, spacing: YolloaSpacing.sm) {
                    YolloaIconBadge(
                        icon: benefit.emoji,
                        color: benefit.badgeColor,
                        size: 38
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(benefit.title)
                            .font(YolloaTypography.cardTitle)
                            .foregroundStyle(YolloaColor.primaryInk)

                        Text(benefit.subtitle)
                            .font(YolloaTypography.cardSubtitle)
                            .foregroundStyle(YolloaColor.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .yolloaCardStyle()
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
            HStack(alignment: .center, spacing: YolloaSpacing.md) {
                selectionIndicator

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    HStack(spacing: YolloaSpacing.xs) {
                        Text(plan.title)
                            .font(YolloaTypography.cardTitle)
                            .foregroundStyle(YolloaColor.primaryInk)

                        if let badgeText = plan.badgeText, !badgeText.isEmpty {
                            Text(badgeText)
                                .font(YolloaTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(YolloaColor.invertedInk)
                                .padding(.horizontal, YolloaSpacing.xs)
                                .padding(.vertical, 3)
                                .background(YolloaColor.periwinkleAccent, in: Capsule())
                        }

                        if isActivePlan {
                            Text("Active")
                                .font(YolloaTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(YolloaColor.success)
                                .padding(.horizontal, YolloaSpacing.xs)
                                .padding(.vertical, 3)
                                .background(YolloaColor.success.opacity(0.14), in: Capsule())
                        }
                    }

                    Text(plan.trialDescription ?? plan.subtitle)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: YolloaSpacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(plan.displayPrice)
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text(plan.periodLabel)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
            }
            .padding(YolloaSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .fill(isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.tertiaryInk,
                    lineWidth: 2
                )
                .frame(width: 22, height: 22)

            if isSelected {
                Circle()
                    .fill(YolloaColor.periwinkleAccent)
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
        let accent = isError ? YolloaColor.destructive : YolloaColor.success
        let icon = isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(YolloaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
