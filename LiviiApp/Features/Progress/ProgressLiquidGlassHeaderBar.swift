import SwiftUI

/// Liquid Glass top header bar for the Progress tab matching Screen 01.
public struct ProgressLiquidGlassHeaderBar: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let profileDisplayName: String
    public let shareSummaryText: String
    public let onTapProfile: () -> Void
    public let onOpenSettings: () -> Void

    public init(
        profileDisplayName: String,
        shareSummaryText: String,
        onTapProfile: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void
    ) {
        self.profileDisplayName = profileDisplayName
        self.shareSummaryText = shareSummaryText
        self.onTapProfile = onTapProfile
        self.onOpenSettings = onOpenSettings
    }

    public var body: some View {
        GlassEffectContainer(spacing: LiviiSpacing.sm) {
            HStack(alignment: .center, spacing: LiviiSpacing.sm) {
                profilePillButton
                Spacer(minLength: LiviiSpacing.xs)
                trailingActionCapsule
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var profilePillButton: some View {
        Button(action: onTapProfile) {
            Text(displayTitle)
                .font(LiviiTypography.outfit(size: 17, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(LiviiColor.primaryInk)
                .lineLimit(1)
                .padding(.horizontal, LiviiSpacing.lg)
                .frame(minWidth: 72, minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Capsule())
        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Capsule())
        .accessibilityLabel("Profile: \(displayTitle)")
        .accessibilityHint("Edits your profile name")
    }

    private var trailingActionCapsule: some View {
        HStack(spacing: LiviiSpacing.xxs) {
            ShareLink(item: shareSummaryText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Share progress")
            .accessibilityHint("Shares a summary of your Livii progress")

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityHint("Opens app settings")
        }
        .padding(.horizontal, LiviiSpacing.xxs)
        .frame(minHeight: 44)
        .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Capsule())
        .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(
                    reduceTransparency ? LiviiColor.divider : Color.clear,
                    lineWidth: reduceTransparency ? 1 : 0
                )
        )
    }

    private var displayTitle: String {
        let trimmed = profileDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Livii" : trimmed
    }
}
