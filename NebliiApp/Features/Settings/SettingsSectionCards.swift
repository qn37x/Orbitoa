import SwiftUI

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
