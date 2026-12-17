import SwiftUI

/// Primary 56pt capsule CTA button with left-aligned label and trailing icon.
public struct OrbitoaPrimaryButton: View {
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
            HStack(spacing: OrbitoaSpacing.sm) {
                Text(title)
                    .font(OrbitoaTypography.ctaLabel)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: OrbitoaSpacing.sm)

                Image(systemName: trailingSystemImage)
                    .font(.system(.body, weight: .semibold))
                    .accessibilityHidden(true)
            }
            .foregroundStyle(OrbitoaColor.invertedInk)
            .padding(.horizontal, OrbitoaSpacing.lg)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                Capsule()
                    .fill(isEnabled ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk)
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(title)
    }
}

/// Outlined secondary capsule button.
public struct OrbitoaSecondaryButton: View {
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
            HStack(spacing: OrbitoaSpacing.xs) {
                if let leadingSystemImage {
                    Image(systemName: leadingSystemImage)
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(OrbitoaTypography.ctaLabel)
            }
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, OrbitoaSpacing.lg)
            .frame(minHeight: 48)
            .background(
                Capsule()
                    .fill(OrbitoaColor.elevatedSurface)
            )
            .overlay(
                Capsule()
                    .strokeBorder(OrbitoaColor.divider, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// Pastel rounded-square icon badge used on task rows and routines.
public struct OrbitoaIconBadge: View {
    public let icon: String
    public let isSystemImage: Bool
    public let color: OrbitoaBadgeColor
    public let size: CGFloat

    public init(
        icon: String,
        isSystemImage: Bool = false,
        color: OrbitoaBadgeColor,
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
public struct OrbitoaSectionPillHeader: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let title: String
    public let count: Int
    public let systemImage: String
    public let isExpanded: Bool
    public let onToggle: () -> Void

    public init(
        title: String,
        count: Int,
        systemImage: String,
        isExpanded: Bool,
        onToggle: @escaping () -> Void
    ) {
        self.title = title
        self.count = count
        self.systemImage = systemImage
        self.isExpanded = isExpanded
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
            HStack(spacing: OrbitoaSpacing.xs) {
                Image(systemName: systemImage)
                    .font(.system(.caption, weight: .bold))
                    .foregroundStyle(OrbitoaColor.periwinkleAccent)
                    .accessibilityHidden(true)

                Text("\(title.uppercased()) (\(count))")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                Image(systemName: "chevron.right")
                    .font(.system(.caption2, weight: .bold))
                    .foregroundStyle(OrbitoaColor.tertiaryInk)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, OrbitoaSpacing.sm)
            .padding(.vertical, OrbitoaSpacing.xs)
            .frame(minHeight: 44)
            .background(OrbitoaColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), \(count) items")
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Double tap to \(isExpanded ? "collapse" : "expand") section")
    }
}

/// Editorial banner encouraging Pro upgrade.
public struct OrbitoaSupportProBanner: View {
    public let onTapPro: () -> Void

    public init(onTapPro: @escaping () -> Void) {
        self.onTapPro = onTapPro
    }

    public var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Text("Your support allows us to exist 💜")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(2)

            Spacer(minLength: OrbitoaSpacing.xs)

            Button(action: onTapPro) {
                Text("Get Pro")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(OrbitoaColor.invertedInk)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .frame(minHeight: 44)
                    .background(OrbitoaColor.periwinkleAccent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Get Pro")
            .accessibilityHint("Opens Orbitoa Pro subscription options")
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, OrbitoaSpacing.xs)
        .background(
            OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
    }
}

/// Clamped `0...1` horizontal progress bar in Orbitoa periwinkle.
public struct OrbitoaProgressTrack: View {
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
                    .fill(OrbitoaColor.lavenderSurface)

                Capsule()
                    .fill(OrbitoaColor.periwinkleAccent)
                    .frame(width: max(0, proxy.size.width * normalizedProgress))
            }
        }
        .frame(height: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Progress")
        .accessibilityValue("\(Int((normalizedProgress * 100).rounded())) percent")
    }
}
