import SwiftUI

public extension View {
    /// Applies Livii's elevated card surface styling on pure-black OLED dark mode.
    func liviiCardStyle(cornerRadius: CGFloat = LiviiRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(LiviiColor.elevatedSurface, in: shape)
            .overlay(shape.strokeBorder(LiviiColor.divider, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 3)
    }
}
