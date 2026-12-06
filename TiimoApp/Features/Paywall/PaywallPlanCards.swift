import SwiftUI

/// Card listing core features included with Tiimo Pro.
public struct PaywallBenefitsCard: View {
    public let benefits: [PaywallBenefit]

    public init(benefits: [PaywallBenefit] = PaywallBenefit.defaultBenefits) {
        self.benefits = benefits
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            Text("Everything inside Tiimo Pro")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            ForEach(benefits) { benefit in
                HStack(alignment: .top, spacing: TiimoSpacing.sm) {
                    TiimoIconBadge(
                        icon: benefit.emoji,
                        color: benefit.badgeColor,
                        size: 38
                    )

                    VStack(alignment: .leading, spacing: 2) {
                        Text(benefit.title)
                            .font(TiimoTypography.cardTitle)
                            .foregroundStyle(TiimoColor.primaryInk)

                        Text(benefit.subtitle)
                            .font(TiimoTypography.cardSubtitle)
                            .foregroundStyle(TiimoColor.secondaryInk)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tiimoCardStyle()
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
            HStack(alignment: .center, spacing: TiimoSpacing.md) {
                selectionIndicator

                VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                    HStack(spacing: TiimoSpacing.xs) {
                        Text(plan.title)
                            .font(TiimoTypography.cardTitle)
                            .foregroundStyle(TiimoColor.primaryInk)

                        if let badgeText = plan.badgeText, !badgeText.isEmpty {
                            Text(badgeText)
                                .font(TiimoTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(TiimoColor.invertedInk)
                                .padding(.horizontal, TiimoSpacing.xs)
                                .padding(.vertical, 3)
                                .background(TiimoColor.periwinkleAccent, in: Capsule())
                        }

                        if isActivePlan {
                            Text("Active")
                                .font(TiimoTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(TiimoColor.success)
                                .padding(.horizontal, TiimoSpacing.xs)
                                .padding(.vertical, 3)
                                .background(TiimoColor.success.opacity(0.14), in: Capsule())
                        }
                    }

                    Text(plan.trialDescription ?? plan.subtitle)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: TiimoSpacing.xs)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(plan.displayPrice)
                        .font(TiimoTypography.editorialHeadline)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text(plan.periodLabel)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
            }
            .padding(TiimoSpacing.md)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .fill(isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.tertiaryInk,
                    lineWidth: 2
                )
                .frame(width: 22, height: 22)

            if isSelected {
                Circle()
                    .fill(TiimoColor.periwinkleAccent)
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
        let accent = isError ? TiimoColor.destructive : TiimoColor.success
        let icon = isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(TiimoSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
