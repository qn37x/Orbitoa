import SwiftUI

/// Applies a Liquid Glass surface when transparency is allowed, or a high-contrast opaque card fallback.
public struct TiimoGlassSurfaceModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat = TiimoRadius.card) {
        self.cornerRadius = cornerRadius
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content
                .background(TiimoColor.elevatedSurface, in: shape)
                .overlay(
                    shape.strokeBorder(TiimoColor.divider, lineWidth: 1)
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
                shape.strokeBorder(TiimoColor.divider.opacity(0.75), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 6)
    }
}

public extension View {
    /// Applies Tiimo's adaptive Liquid Glass surface with Reduce Transparency fallback.
    func tiimoGlassSurface(cornerRadius: CGFloat = TiimoRadius.card) -> some View {
        modifier(TiimoGlassSurfaceModifier(cornerRadius: cornerRadius))
    }

    /// Applies Tiimo's elevated card surface styling.
    func tiimoCardStyle(cornerRadius: CGFloat = TiimoRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(TiimoColor.elevatedSurface, in: shape)
            .overlay(
                shape.strokeBorder(TiimoColor.divider, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.04), radius: 8, x: 0, y: 3)
    }
}
