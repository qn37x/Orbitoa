import SwiftUI

/// Primary 54pt Grok-Bot-styled capsule CTA in Cosmic Latte (Dark) and Charcoal + Latte Ink (Light).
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
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                Capsule()
                    .fill(isEnabled ? LiviiColor.warmCream : LiviiColor.tertiaryInk)
            )
            .overlay(
                Capsule()
                    .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}

/// Outlined secondary capsule button matching Grok Bot's crisp control border.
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
            .frame(minHeight: 46)
            .background(
                Capsule()
                    .fill(LiviiColor.elevatedSurface)
            )
            .overlay(
                Capsule()
                    .strokeBorder(LiviiColor.controlBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Calm squircle icon badge used on task rows, onboarding cards, and routines.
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
        let cornerRadius = size * 0.30
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape.fill(color.fillColor)

            if isSystemImage {
                Image(systemName: icon)
                    .font(.system(size: size * 0.42, weight: .semibold))
                    .foregroundStyle(color.foregroundColor)
            } else {
                Text(icon)
                    .font(.system(size: size * 0.48))
            }
        }
        .frame(width: size, height: size)
        .overlay(shape.strokeBorder(Color.black.opacity(0.08), lineWidth: 0.75))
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
            .frame(minHeight: 34)
            .background(tintSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count) items")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Double tap to \(isExpanded ? "collapse" : "expand") section")
    }
}

/// Clamped `0...1` horizontal progress bar in Grok Bot × Cosmic Latte style.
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
        .frame(height: 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((normalizedProgress * 100).rounded())) percent")
    }
}
