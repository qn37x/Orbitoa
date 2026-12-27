import SwiftUI

/// Circular Cosmic Latte (`#FFF8E7`) lock badge paired with `#111111` ink for gated rows.
public struct SettingsRowDivider: View {
    public init() {}

    public var body: some View {
        Rectangle()
            .fill(LiviiColor.divider)
            .frame(height: 1)
            .padding(.horizontal, LiviiSpacing.md)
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
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Text(title)
                .font(LiviiTypography.outfit(size: 16, weight: .semibold, relativeTo: .headline))
                .foregroundStyle(LiviiColor.secondaryInk)
                .padding(.leading, LiviiSpacing.xxs)

            VStack(spacing: 0) {
                content()
            }
            .background(
                LiviiColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                    .strokeBorder(LiviiColor.divider, lineWidth: 1)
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
            HStack(spacing: LiviiSpacing.sm) {
                Text(title)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(LiviiColor.primaryInk)

                Spacer(minLength: LiviiSpacing.xs)

                Text(value)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .padding(.horizontal, LiviiSpacing.md)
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
            HStack(spacing: LiviiSpacing.xs) {
                Text(title)
                    .font(.system(size: 16, weight: .regular, design: .default))
                    .foregroundStyle(LiviiColor.primaryInk)

                Spacer(minLength: LiviiSpacing.xs)

                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(LiviiColor.warmCream)
                } else {
                    if let trailingValue, !trailingValue.isEmpty {
                        Text(trailingValue)
                            .font(.system(size: 16, weight: .regular, design: .default))
                            .foregroundStyle(LiviiColor.secondaryInk)
                            .lineLimit(1)
                    }

                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(LiviiColor.warmCream)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, LiviiSpacing.md)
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
        HStack(spacing: LiviiSpacing.sm) {
            Text(title)
                .font(.system(size: 16, weight: .regular, design: .default))
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer(minLength: LiviiSpacing.xs)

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
                        .foregroundStyle(LiviiColor.secondaryInk)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LiviiColor.warmCream)
                        .accessibilityHidden(true)
                }
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("\(title), \(selectedLabel)")
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
    }
}
