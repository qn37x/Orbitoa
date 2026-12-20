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
        OrbitoaGlassEffectContainer(spacing: OrbitoaSpacing.sm) {
            HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
                profilePillButton
                Spacer(minLength: OrbitoaSpacing.xs)
                trailingActionCapsule
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var profilePillButton: some View {
        Button(action: onTapProfile) {
            Text(displayTitle)
                .font(OrbitoaTypography.outfit(size: 17, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(1)
                .padding(.horizontal, OrbitoaSpacing.lg)
                .frame(minWidth: 72, minHeight: 44)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .orbitoaGlassCapsule(isInteractive: true)
        .accessibilityLabel("Profile: \(displayTitle)")
        .accessibilityHint("Edits your profile name")
    }

    private var trailingActionCapsule: some View {
        HStack(spacing: OrbitoaSpacing.xxs) {
            ShareLink(item: shareSummaryText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Share progress")
            .accessibilityHint("Shares a summary of your Orbitoa progress")

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Settings")
            .accessibilityHint("Opens app settings")
        }
        .padding(.horizontal, OrbitoaSpacing.xxs)
        .frame(minHeight: 44)
        .orbitoaGlassCapsule(isInteractive: true)
        .overlay(
            Capsule()
                .strokeBorder(
                    reduceTransparency ? OrbitoaColor.divider : Color.clear,
                    lineWidth: reduceTransparency ? 1 : 0
                )
        )
    }

    private var displayTitle: String {
        let trimmed = profileDisplayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Orbitoa" : trimmed
    }
}
