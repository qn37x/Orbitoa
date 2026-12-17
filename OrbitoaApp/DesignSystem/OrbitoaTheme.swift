import SwiftUI

/// Applies a Liquid Glass surface when transparency is allowed, or a high-contrast opaque card fallback.
public struct OrbitoaGlassSurfaceModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = OrbitoaRadius.card) {
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content
                .background(OrbitoaColor.elevatedSurface, in: shape)
                .overlay(
                    shape.strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                )
        } else {
            translucentSurface(for: content, shape: shape)
        }
    }

    @ViewBuilder
    private func translucentSurface(
        for content: Content,
        shape: RoundedRectangle
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular, in: shape)
        } else {
            materialSurface(for: content, shape: shape)
        }
        #else
        materialSurface(for: content, shape: shape)
        #endif
    }

    private func materialSurface(
        for content: Content,
        shape: RoundedRectangle
    ) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .overlay(
                shape.strokeBorder(OrbitoaColor.divider.opacity(0.75), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 6)
    }
}

public extension View {
    /// Applies Orbitoa's adaptive Liquid Glass surface with Reduce Transparency fallback.
    func orbitoaGlassSurface(cornerRadius: CGFloat = OrbitoaRadius.card) -> some View {
        modifier(OrbitoaGlassSurfaceModifier(cornerRadius: cornerRadius))
    }

    /// Applies Orbitoa's elevated card surface styling.
    func orbitoaCardStyle(cornerRadius: CGFloat = OrbitoaRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(OrbitoaColor.elevatedSurface, in: shape)
            .overlay(
                shape.strokeBorder(OrbitoaColor.divider, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
    }
}
