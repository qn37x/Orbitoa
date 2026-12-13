import SwiftUI

/// Account summary and Yolloa Pro upgrade card shown at the top of App Settings.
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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(
                    mood: (profile?.subscriptionTier.isPro ?? false) ? .happy : .idle,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile?.displayName ?? "Yolloa Friend")
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text(accountSubtitle)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                Spacer(minLength: YolloaSpacing.xs)

                tierBadge
            }

            if let onOpenAccount {
                YolloaSecondaryButton(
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
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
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
            .font(YolloaTypography.caption)
            .fontWeight(.bold)
            .foregroundStyle(tier.isPro ? YolloaColor.invertedInk : YolloaColor.primaryInk)
            .padding(.horizontal, YolloaSpacing.sm)
            .padding(.vertical, 5)
            .background(
                tier.isPro ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface,
                in: Capsule()
            )
    }

    @ViewBuilder
    private var proBannerRow: some View {
        let isPro = profile?.subscriptionTier.isPro ?? false
        if !isPro {
            if let onOpenPaywall {
                YolloaSupportProBanner(onTapPro: onOpenPaywall)
            } else {
                NavigationLink {
                    PaywallView()
                } label: {
                    proLinkCapsule(title: "Unlock Yolloa Pro 💜")
                }
                .buttonStyle(.plain)
            }
        } else if let onOpenPaywall {
            Button(action: onOpenPaywall) {
                proLinkCapsule(title: "View Yolloa Pro Plan")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View Yolloa Pro plan")
        } else {
            NavigationLink {
                PaywallView()
            } label: {
                proLinkCapsule(title: "View Yolloa Pro Plan")
            }
            .buttonStyle(.plain)
        }
    }

    private func navButtonPillLabel(title: String, systemImage: String) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(.subheadline, weight: .semibold))
                .accessibilityHidden(true)
            Text(title)
                .font(YolloaTypography.ctaLabel)
        }
        .foregroundStyle(YolloaColor.primaryInk)
        .padding(.horizontal, YolloaSpacing.lg)
        .frame(minHeight: 48)
        .background(Capsule().fill(YolloaColor.elevatedSurface))
        .overlay(Capsule().strokeBorder(YolloaColor.divider, lineWidth: 1.5))
    }

    private func proLinkCapsule(title: String) -> some View {
        HStack {
            Text(title)
                .font(YolloaTypography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(YolloaColor.primaryInk)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(YolloaColor.periwinkleAccent)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, YolloaSpacing.md)
        .frame(minHeight: 44)
        .background(
            YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
        )
    }
}

/// Reusable navigation row styled for Settings integration and support destinations.
public struct SettingsNavRowCard: View {
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let badgeColor: YolloaBadgeColor
    public let trailingBadge: String?
    public let isDestructive: Bool

    public init(
        title: String,
        subtitle: String,
        systemImage: String,
        badgeColor: YolloaBadgeColor,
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
        HStack(spacing: YolloaSpacing.sm) {
            YolloaIconBadge(
                icon: systemImage,
                isSystemImage: true,
                color: badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(isDestructive ? YolloaColor.destructive : YolloaColor.primaryInk)

                Text(subtitle)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .lineLimit(2)
            }

            Spacer(minLength: YolloaSpacing.xs)

            if let trailingBadge, !trailingBadge.isEmpty {
                Text(trailingBadge)
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .padding(.horizontal, YolloaSpacing.xs)
                    .padding(.vertical, 4)
                    .background(YolloaColor.lavenderSurface, in: Capsule())
            }

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(YolloaColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .yolloaCardStyle()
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
