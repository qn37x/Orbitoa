import SwiftUI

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
