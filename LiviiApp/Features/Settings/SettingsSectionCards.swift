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
        let accent = isError ? LiviiColor.destructive : LiviiColor.success
        let icon = isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill"
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: icon)
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            Text(text)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(LiviiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            accent.opacity(0.12),
            in: RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
