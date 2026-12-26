import SwiftUI

public extension View {
    /// Applies Neblii's elevated card surface styling on pure-black OLED dark mode.
    func nebliiCardStyle(cornerRadius: CGFloat = NebliiRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(NebliiColor.elevatedSurface, in: shape)
            .overlay(shape.strokeBorder(NebliiColor.divider, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 3)
    }
}
