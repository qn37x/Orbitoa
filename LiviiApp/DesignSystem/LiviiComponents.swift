import SwiftUI

/// Primary 56pt capsule CTA button with left-aligned label and trailing icon.
public struct LiviiPrimaryButton: View {
    public let title: String
    public let trailingSystemImage: String
    public let isEnabled: Bool
    public let action: () -> Void

    public init(
        title: String,
        trailingSystemImage: String = "arrow.right",
        isEnabled: Bool = true,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.trailingSystemImage = trailingSystemImage
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: LiviiSpacing.sm) {
                Text(title)
                    .font(LiviiTypography.ctaLabel)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: LiviiSpacing.sm)

                Image(systemName: trailingSystemImage)
                    .font(.system(.body, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(LiviiColor.invertedInk)
            .padding(.horizontal, LiviiSpacing.lg)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                Capsule()
                    .fill(isEnabled ? LiviiColor.warmCream : LiviiColor.tertiaryInk)
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}

/// Outlined secondary capsule button.
public struct LiviiSecondaryButton: View {
    public let title: String
    public let leadingSystemImage: String?
    public let action: () -> Void

    public init(
        title: String,
        leadingSystemImage: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.leadingSystemImage = leadingSystemImage
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: LiviiSpacing.xs) {
                if let leadingSystemImage {
                    Image(systemName: leadingSystemImage)
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(LiviiTypography.ctaLabel)
            }
            .foregroundStyle(LiviiColor.primaryInk)
            .padding(.horizontal, LiviiSpacing.lg)
            .frame(minHeight: 48)
            .background(
                Capsule()
                    .fill(LiviiColor.elevatedSurface)
            )
            .overlay(
                Capsule()
                    .strokeBorder(LiviiColor.divider, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Pastel rounded-square icon badge used on task rows and routines.
public struct LiviiIconBadge: View {
    public let icon: String
    public let isSystemImage: Bool
    public let color: LiviiBadgeColor
    public let size: CGFloat

    public init(
        icon: String,
        isSystemImage: Bool = false,
        color: LiviiBadgeColor,
        size: CGFloat = 40
    ) {
        self.icon = icon
        self.isSystemImage = isSystemImage
        self.color = color
        self.size = size
    }

    public var body: some View {
        let cornerRadius = size * 0.32
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(color.fillColor)

            if isSystemImage {
                Image(systemName: icon)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundStyle(color.foregroundColor)
            } else {
                Text(icon)
                    .font(.system(size: size * 0.5))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Collapsible uppercase tracked pill header such as `ANYTIME (1)`.
public struct LiviiSectionPillHeader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let title: String
    public let count: Int
    public let systemImage: String
    public let isExpanded: Bool
    public let tintSurface: Color
    public let iconTint: Color
    public let onToggle: () -> Void

    public init(
        title: String,
        count: Int,
        systemImage: String,
        isExpanded: Bool,
        tintSurface: Color = LiviiColor.oledElevated,
        iconTint: Color = LiviiColor.warmCream,
        onToggle: @escaping () -> Void
    ) {
        self.title = title
        self.count = count
        self.systemImage = systemImage
        self.isExpanded = isExpanded
        self.tintSurface = tintSurface
        self.iconTint = iconTint
        self.onToggle = onToggle
    }

    public var body: some View {
        Button {
            if reduceMotion {
                onToggle()
            } else {
                withAnimation(.snappy(duration: 0.25)) {
                    onToggle()
                }
            }
        } label: {
            HStack(spacing: LiviiSpacing.xs) {
                Image(systemName: systemImage)
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(iconTint)
                    .accessibilityHidden(true)

                Text("\(title.uppercased()) (\(count))")
                    .font(LiviiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(LiviiColor.primaryInk)

                Image(systemName: "chevron.down")
                    .font(.system(.caption2, weight: .bold))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .rotationEffect(.degrees(isExpanded ? 0 : -90))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, LiviiSpacing.sm)
            .padding(.vertical, LiviiSpacing.xs)
            .frame(minHeight: 36)
            .background(tintSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(LiviiColor.divider.opacity(0.65), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count) items")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Double tap to \(isExpanded ? "collapse" : "expand") section")
    }
}

/// Clamped `0...1` horizontal progress bar in Livii warm cream accent.
public struct LiviiProgressTrack: View {
    public let progress: Double

    public init(progress: Double) {
        self.progress = progress
    }

    public var normalizedProgress: Double {
        guard progress.isFinite else { return 0.0 }
        return min(max(progress, 0.0), 1.0)
    }

    public var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LiviiColor.oledElevated)

                Capsule()
                    .fill(LiviiColor.warmCream)
                    .frame(width: max(0, proxy.size.width * normalizedProgress))
            }
        }
        .frame(height: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((normalizedProgress * 100).rounded())) percent")
    }
}
