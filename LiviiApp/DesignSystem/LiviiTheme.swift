import SwiftUI

public extension View {
    /// Applies Grok Bot's crisp flat-elevated squircle card styling with 1pt hairline border.
    func liviiCardStyle(cornerRadius: CGFloat = LiviiRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(LiviiColor.elevatedSurface, in: shape)
            .overlay(shape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.03), radius: 4, x: 0, y: 1)
    }
}
