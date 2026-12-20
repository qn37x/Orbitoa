import SwiftUI

/// Circular Cosmic Latte (`#FFF8E7`) lock badge paired with `#111111` ink for gated rows.
public struct SettingsLockedBadge: View {
    public init() {}

    public var body: some View {
        Image(systemName: "lock.fill")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(OrbitoaColor.cosmicLatteInk)
            .frame(width: 28, height: 28)
            .background(OrbitoaColor.cosmicLatte, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Hairline horizontal divider inset 16pt inside grouped Settings cards.
public struct SettingsRowDivider: View {
    public init() {}

    public var body: some View {
        Rectangle()
            .fill(OrbitoaColor.divider)
            .frame(height: 1)
            .padding(.horizontal, OrbitoaSpacing.md)
    }
}

/// Grouped section header (`Outfit` 16pt semibold) + 20pt-radius `elevatedSurface` card container.
public struct SettingsSectionContainer<Content: View>: View {
    public let title: String
    private let content: () -> Content

    public init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            Text(title)
                .font(OrbitoaTypography.outfit(size: 16, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .padding(.leading, OrbitoaSpacing.xxs)

            VStack(spacing: 0) {
                content()
            }
            .background(
                OrbitoaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
            )
        }
    }
}

/// Tappable row displaying a title and a trailing secondary value without a chevron.
public struct SettingsValueRow: View {
    public let title: String
    public let value: String
    public let action: () -> Void

    public init(title: String, value: String, action: @escaping () -> Void) {
        self.title = title
        self.value = value
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Text(title)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer(minLength: OrbitoaSpacing.xs)

                Text(value)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(value)")
    }
}

/// Tappable row displaying a title, optional trailing value or spinner, and disclosure chevron.
public struct SettingsNavigationRow: View {
    public let title: String
    public let trailingValue: String?
    public let isLoading: Bool
    public let action: () -> Void

    public init(
        title: String,
        trailingValue: String? = nil,
        isLoading: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.trailingValue = trailingValue
        self.isLoading = isLoading
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OrbitoaSpacing.xs) {
                Text(title)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer(minLength: OrbitoaSpacing.xs)

                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(OrbitoaColor.warmCream)
                } else {
                    if let trailingValue, !trailingValue.isEmpty {
                        Text(trailingValue)
                            .font(.system(size: 16, weight: .regular, design: .default))
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                            .lineLimit(1)
                    }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.warmCream)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isLoading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        if let trailingValue, !trailingValue.isEmpty {
            return "\(title), \(trailingValue)"
        }
        return title
    }
}

/// Tappable row displaying a title and a trailing Cosmic Latte lock badge.
public struct SettingsLockedRow: View {
    public let title: String
    public let action: () -> Void

    public init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Text(title)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Spacer(minLength: OrbitoaSpacing.xs)

                SettingsLockedBadge()
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), Orbitoa Pro feature")
    }
}

/// Inline picker menu row showing the active value and `chevron.up.chevron.down` indicator.
public struct SettingsMenuRow<Option: Identifiable & Hashable>: View {
    public let title: String
    public let selectedLabel: String
    public let options: [Option]
    public let selectedOption: Option
    public let labelForOption: (Option) -> String
    public let onSelect: (Option) -> Void

    public init(
        title: String,
        selectedLabel: String,
        options: [Option],
        selectedOption: Option,
        labelForOption: @escaping (Option) -> String,
        onSelect: @escaping (Option) -> Void
    ) {
        self.title = title
        self.selectedLabel = selectedLabel
        self.options = options
        self.selectedOption = selectedOption
        self.labelForOption = labelForOption
        self.onSelect = onSelect
    }

    public var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Text(title)
                .font(.system(size: 16, weight: .regular, design: .default))
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer(minLength: OrbitoaSpacing.xs)

            Menu {
                ForEach(options) { option in
                    Button {
                        onSelect(option)
                    } label: {
                        if option == selectedOption {
                            Label(labelForOption(option), systemImage: "checkmark")
                        } else {
                            Text(labelForOption(option))
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Text(selectedLabel)
                        .font(.system(size: 16, weight: .regular, design: .default))
                        .foregroundStyle(OrbitoaColor.secondaryInk)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.warmCream)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(title), \(selectedLabel)")
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }
}

/// Centered destructive action row (such as `Delete account`) inside a grouped Settings card.
public struct SettingsDestructiveRow: View {
    public let title: String
    public let action: () -> Void

    public init(title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    public var body: some View {
        Button(role: .destructive, action: action) {
            Text(title)
                .font(.system(size: 16, weight: .medium, design: .default))
                .foregroundStyle(OrbitoaColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .center)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
