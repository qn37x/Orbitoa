import SwiftUI

/// Floating Cosmic Latte (`#FFF8E7`) upgrade pill banner pinned above the tab bar in Settings.
public struct SettingsProBannerView: View {
    public let action: () -> Void

    public init(action: @escaping () -> Void) {
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: OrbitoaSpacing.xs) {
                HStack(spacing: 6) {
                    Text("Make more room for your plans")
                        .font(.system(size: 15, weight: .medium, design: .default))
                        .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)

                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                        .accessibilityHidden(true)
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                Text("Get Pro")
                    .font(.system(size: 15, weight: .bold, design: .default))
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
            }
            .padding(.horizontal, OrbitoaSpacing.lg)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(OrbitoaColor.cosmicLatte, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(OrbitoaColor.cosmicLatteInk.opacity(0.08), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 14, x: 0, y: 6)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Make more room for your plans. Get Pro.")
        .accessibilityHint("Opens Orbitoa Pro details")
    }
}
