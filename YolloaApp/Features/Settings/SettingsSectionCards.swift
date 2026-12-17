import SwiftUI

/// Account summary card shown at the top of App Settings.
public struct SettingsAccountProCard: View {
    public let profile: UserProfile?
    public let onOpenAccount: (() -> Void)?

    public init(
        profile: UserProfile?,
        onOpenAccount: (() -> Void)? = nil
    ) {
        self.profile = profile
        self.onOpenAccount = onOpenAccount
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(
                    mood: .idle,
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
