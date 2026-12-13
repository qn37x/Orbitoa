import SwiftUI

/// Applies a Liquid Glass surface when transparency is allowed, or a high-contrast opaque card fallback.
public struct YolloaGlassSurfaceModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = YolloaRadius.card) {
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content
                .background(YolloaColor.elevatedSurface, in: shape)
                .overlay(
                    shape.strokeBorder(YolloaColor.divider, lineWidth: 1)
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
                shape.strokeBorder(YolloaColor.divider.opacity(0.75), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 6)
    }
}

public extension View {
    /// Applies Yolloa's adaptive Liquid Glass surface with Reduce Transparency fallback.
    func yolloaGlassSurface(cornerRadius: CGFloat = YolloaRadius.card) -> some View {
        modifier(YolloaGlassSurfaceModifier(cornerRadius: cornerRadius))
    }

    /// Applies Yolloa's elevated card surface styling.
    func yolloaCardStyle(cornerRadius: CGFloat = YolloaRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(YolloaColor.elevatedSurface, in: shape)
            .overlay(
                shape.strokeBorder(YolloaColor.divider, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
    }
}
