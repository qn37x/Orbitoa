import SwiftUI

/// Account summary and Orbitoa Pro upgrade card shown at the top of App Settings.
public struct SettingsAccountProCard: View {
    public let profile: UserProfile?
    public let onOpenAccount: (() -> Void)?
    public let onOpenPaywall: (() -> Void)?

    public init(
        profile: UserProfile?,
        onOpenAccount: (() -> Void)? = nil,
        onOpenPaywall: (() -> Void)? = nil
    ) {
        self.profile = profile
        self.onOpenAccount = onOpenAccount
        self.onOpenPaywall = onOpenPaywall
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(
                    mood: (profile?.subscriptionTier.isPro ?? false) ? .happy : .idle,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile?.displayName ?? "Orbitoa Friend")
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(accountSubtitle)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                tierBadge
            }

            if let onOpenAccount {
                OrbitoaSecondaryButton(
                    title: profile?.isAuthenticated == true ? "Manage Account" : "Sign In or Account",
                    leadingSystemImage: "person.crop.circle",
                    action: onOpenAccount
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            } else if let profile {
                NavigationLink {
                    AuthAccountView(profile: profile)
                } label: {
                    navButtonPillLabel(
                        title: profile.isAuthenticated ? "Manage Account" : "Sign In or Account",
                        systemImage: "person.crop.circle"
                    )
                }
                .buttonStyle(.plain)
            }

            proBannerRow
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var accountSubtitle: String {
        guard let profile else {
            return "Local workspace"
        }
        if !profile.email.isEmpty {
            return profile.email
        }
        return profile.isAuthenticated ? "Signed in locally" : "Guest • On-device only"
    }

    private var tierBadge: some View {
        let tier = profile?.subscriptionTier ?? .free
        return Text(tier.displayName)
            .font(OrbitoaTypography.caption)
            .fontWeight(.bold)
            .foregroundStyle(tier.isPro ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
            .padding(.horizontal, OrbitoaSpacing.sm)
            .padding(.vertical, 5)
            .background(
                tier.isPro ? OrbitoaColor.periwinkleAccent : OrbitoaColor.lavenderSurface,
                in: Capsule()
            )
    }

    @ViewBuilder
    private var proBannerRow: some View {
        let isPro = profile?.subscriptionTier.isPro ?? false
        if !isPro {
            if let onOpenPaywall {
                OrbitoaSupportProBanner(onTapPro: onOpenPaywall)
            } else {
                NavigationLink {
                    PaywallView()
                } label: {
                    proLinkCapsule(title: "Unlock Orbitoa Pro 💜")
                }
                .buttonStyle(.plain)
            }
        } else if let onOpenPaywall {
            Button(action: onOpenPaywall) {
                proLinkCapsule(title: "View Orbitoa Pro Plan")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View Orbitoa Pro plan")
        } else {
            NavigationLink {
                PaywallView()
            } label: {
                proLinkCapsule(title: "View Orbitoa Pro Plan")
            }
            .buttonStyle(.plain)
        }
    }

    private func navButtonPillLabel(title: String, systemImage: String) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(.subheadline, weight: .semibold))
                .accessibilityHidden(true)
            Text(title)
                .font(OrbitoaTypography.ctaLabel)
        }
        .foregroundStyle(OrbitoaColor.primaryInk)
        .padding(.horizontal, OrbitoaSpacing.lg)
        .frame(minHeight: 48)
        .background(Capsule().fill(OrbitoaColor.elevatedSurface))
        .overlay(Capsule().strokeBorder(OrbitoaColor.divider, lineWidth: 1.5))
    }

    private func proLinkCapsule(title: String) -> some View {
        HStack {
            Text(title)
                .font(OrbitoaTypography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .frame(minHeight: 44)
        .background(
            OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
    }
}

/// Reusable navigation row styled for Settings integration and support destinations.
public struct SettingsNavRowCard: View {
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let badgeColor: OrbitoaBadgeColor
    public let trailingBadge: String?
    public let isDestructive: Bool

    public init(
        title: String,
        subtitle: String,
        systemImage: String,
        badgeColor: OrbitoaBadgeColor,
        trailingBadge: String? = nil,
        isDestructive: Bool = false
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.badgeColor = badgeColor
        self.trailingBadge = trailingBadge
        self.isDestructive = isDestructive
    }

    public var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(
                icon: systemImage,
                isSystemImage: true,
                color: badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(isDestructive ? OrbitoaColor.destructive : OrbitoaColor.primaryInk)

                Text(subtitle)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(2)
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            if let trailingBadge, !trailingBadge.isEmpty {
                Text(trailingBadge)
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, OrbitoaSpacing.xs)
                    .padding(.vertical, 4)
                    .background(OrbitoaColor.lavenderSurface, in: Capsule())
            }

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .orbitoaCardStyle()
        .accessibilityElement(children: .combine)
    }
}

/// Inline status or error banner shown inside Settings and Companion views.
public struct SettingsFeedbackBanner: View {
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
