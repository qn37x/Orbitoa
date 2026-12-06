import SwiftUI

/// Account summary and Tiimo Pro upgrade card shown at the top of App Settings.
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
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            HStack(spacing: TiimoSpacing.md) {
                TiimoOrbMascotView(
                    mood: (profile?.subscriptionTier.isPro ?? false) ? .happy : .idle,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile?.displayName ?? "Tiimo Friend")
                        .font(TiimoTypography.editorialHeadline)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text(accountSubtitle)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }

                Spacer(minLength: TiimoSpacing.xs)

                tierBadge
            }

            if let onOpenAccount {
                TiimoSecondaryButton(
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
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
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
            .font(TiimoTypography.caption)
            .fontWeight(.bold)
            .foregroundStyle(tier.isPro ? TiimoColor.invertedInk : TiimoColor.primaryInk)
            .padding(.horizontal, TiimoSpacing.sm)
            .padding(.vertical, 5)
            .background(
                tier.isPro ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface,
                in: Capsule()
            )
    }

    @ViewBuilder
    private var proBannerRow: some View {
        let isPro = profile?.subscriptionTier.isPro ?? false
        if !isPro {
            if let onOpenPaywall {
                TiimoSupportProBanner(onTapPro: onOpenPaywall)
            } else {
                NavigationLink {
                    PaywallView()
                } label: {
                    proLinkCapsule(title: "Unlock Tiimo Pro 💜")
                }
                .buttonStyle(.plain)
            }
        } else if let onOpenPaywall {
            Button(action: onOpenPaywall) {
                proLinkCapsule(title: "View Tiimo Pro Plan")
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View Tiimo Pro plan")
        } else {
            NavigationLink {
                PaywallView()
            } label: {
                proLinkCapsule(title: "View Tiimo Pro Plan")
            }
            .buttonStyle(.plain)
        }
    }

    private func navButtonPillLabel(title: String, systemImage: String) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(.subheadline, weight: .semibold))
                .accessibilityHidden(true)
            Text(title)
                .font(TiimoTypography.ctaLabel)
        }
        .foregroundStyle(TiimoColor.primaryInk)
        .padding(.horizontal, TiimoSpacing.lg)
        .frame(minHeight: 48)
        .background(Capsule().fill(TiimoColor.elevatedSurface))
        .overlay(Capsule().strokeBorder(TiimoColor.divider, lineWidth: 1.5))
    }

    private func proLinkCapsule(title: String) -> some View {
        HStack {
            Text(title)
                .font(TiimoTypography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(TiimoColor.primaryInk)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(TiimoColor.periwinkleAccent)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, TiimoSpacing.md)
        .frame(minHeight: 44)
        .background(
            TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
        )
    }
}

/// Reusable navigation row styled for Settings integration and support destinations.
public struct SettingsNavRowCard: View {
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let badgeColor: TiimoBadgeColor
    public let trailingBadge: String?
    public let isDestructive: Bool

    public init(
        title: String,
        subtitle: String,
        systemImage: String,
        badgeColor: TiimoBadgeColor,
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
        HStack(spacing: TiimoSpacing.sm) {
            TiimoIconBadge(
                icon: systemImage,
                isSystemImage: true,
                color: badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(isDestructive ? TiimoColor.destructive : TiimoColor.primaryInk)

                Text(subtitle)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .lineLimit(2)
            }

            Spacer(minLength: TiimoSpacing.xs)

            if let trailingBadge, !trailingBadge.isEmpty {
                Text(trailingBadge)
                    .font(TiimoTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .padding(.horizontal, TiimoSpacing.xs)
                    .padding(.vertical, 4)
                    .background(TiimoColor.lavenderSurface, in: Capsule())
            }

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(TiimoColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .tiimoCardStyle()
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
