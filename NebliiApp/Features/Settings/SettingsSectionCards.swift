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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            HStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(
                    mood: .idle,
                    size: 48
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(profile?.displayName ?? "Neblii Friend")
                        .font(NebliiTypography.editorialHeadline)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(accountSubtitle)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer(minLength: NebliiSpacing.xs)
            }

            if let onOpenAccount {
                NebliiSecondaryButton(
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
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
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
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: systemImage)
                .font(.system(.subheadline, weight: .semibold))
                .accessibilityHidden(true)
            Text(title)
                .font(NebliiTypography.ctaLabel)
        }
        .foregroundStyle(NebliiColor.primaryInk)
        .padding(.horizontal, NebliiSpacing.lg)
        .frame(minHeight: 48)
        .background(Capsule().fill(NebliiColor.elevatedSurface))
        .overlay(Capsule().strokeBorder(NebliiColor.divider, lineWidth: 1.5))
    }
}

/// Reusable navigation row styled for Settings integration and support destinations.
public struct SettingsNavRowCard: View {
    public let title: String
    public let subtitle: String
    public let systemImage: String
    public let badgeColor: NebliiBadgeColor
    public let trailingBadge: String?
    public let isDestructive: Bool

    public init(
        title: String,
        subtitle: String,
        systemImage: String,
        badgeColor: NebliiBadgeColor,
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
        HStack(spacing: NebliiSpacing.sm) {
            NebliiIconBadge(
                icon: systemImage,
                isSystemImage: true,
                color: badgeColor,
                size: 40
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(isDestructive ? NebliiColor.destructive : NebliiColor.primaryInk)

                Text(subtitle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .lineLimit(2)
            }

            Spacer(minLength: NebliiSpacing.xs)

            if let trailingBadge, !trailingBadge.isEmpty {
                Text(trailingBadge)
                    .font(NebliiTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .padding(.horizontal, NebliiSpacing.xs)
                    .padding(.vertical, 4)
                    .background(NebliiColor.lavenderSurface, in: Capsule())
            }

            Image(systemName: "chevron.right")
                .font(.system(.caption, weight: .bold))
                .foregroundStyle(NebliiColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
        .nebliiCardStyle()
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
        let accent = isError ? NebliiColor.destructive : NebliiColor.success
        let icon = isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(NebliiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
