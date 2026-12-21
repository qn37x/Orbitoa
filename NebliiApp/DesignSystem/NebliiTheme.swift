import SwiftUI

/// Applies an adaptive Liquid Glass surface on iOS 26, Material on iOS 18, or opaque OLED fallback.
public struct NebliiGlassSurfaceModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let cornerRadius: CGFloat
    public let isInteractive: Bool

    public init(cornerRadius: CGFloat = NebliiRadius.card, isInteractive: Bool = false) {
        self.cornerRadius = cornerRadius
        self.isInteractive = isInteractive
    }

    public func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if reduceTransparency {
            content
                .background(NebliiColor.elevatedSurface, in: shape)
                .overlay(shape.strokeBorder(NebliiColor.divider, lineWidth: 1))
        } else {
            translucentSurface(for: content, shape: shape)
        }
    }

    @ViewBuilder
    private func translucentSurface(for content: Content, shape: RoundedRectangle) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(isInteractive ? .regular.interactive() : .regular, in: shape)
        } else {
            materialSurface(for: content, shape: shape)
        }
        #else
        materialSurface(for: content, shape: shape)
        #endif
    }

    private func materialSurface(for content: Content, shape: RoundedRectangle) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(NebliiColor.divider.opacity(0.8), lineWidth: 0.75))
            .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 6)
    }
}

/// Applies adaptive Liquid Glass to any SwiftUI `InsettableShape` (such as `Capsule` or `Circle`) with Reduce Transparency fallback.
public struct NebliiGlassShapeModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let shape: S
    public let isInteractive: Bool

    public init(shape: S, isInteractive: Bool = false) {
        self.shape = shape
        self.isInteractive = isInteractive
    }

    public func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(NebliiColor.oledElevated, in: shape)
                .overlay(shape.strokeBorder(NebliiColor.divider, lineWidth: 1))
        } else {
            translucentShape(for: content)
        }
    }

    @ViewBuilder
    private func translucentShape(for content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.glassEffect(isInteractive ? .regular.interactive() : .regular, in: shape)
        } else {
            materialShape(for: content)
        }
        #else
        materialShape(for: content)
        #endif
    }

    private func materialShape(for content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(NebliiColor.divider.opacity(0.8), lineWidth: 0.75))
            .shadow(color: Color.black.opacity(0.14), radius: 10, x: 0, y: 4)
    }
}

/// Groups sibling Liquid Glass controls in a native iOS 26 `GlassEffectContainer`, degrading cleanly on iOS 18.
public struct NebliiGlassEffectContainer<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public let spacing: CGFloat
    private let content: () -> Content

    public init(spacing: CGFloat = NebliiSpacing.xs, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
        if reduceTransparency {
            content()
        } else {
            glassContainerBody
        }
    }

    @ViewBuilder
    private var glassContainerBody: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

public extension View {
    /// Applies Neblii's adaptive Liquid Glass surface with Reduce Transparency fallback.
    func nebliiGlassSurface(
        cornerRadius: CGFloat = NebliiRadius.card,
        isInteractive: Bool = false
    ) -> some View {
        modifier(NebliiGlassSurfaceModifier(cornerRadius: cornerRadius, isInteractive: isInteractive))
    }

    /// Applies Neblii's adaptive Liquid Glass capsule with Reduce Transparency fallback.
    func nebliiGlassCapsule(isInteractive: Bool = false) -> some View {
        modifier(NebliiGlassShapeModifier(shape: Capsule(), isInteractive: isInteractive))
    }

    /// Applies Neblii's adaptive Liquid Glass circle with Reduce Transparency fallback.
    func nebliiGlassCircle(isInteractive: Bool = false) -> some View {
        modifier(NebliiGlassShapeModifier(shape: Circle(), isInteractive: isInteractive))
    }

    /// Applies Neblii's elevated card surface styling on pure-black OLED dark mode.
    func nebliiCardStyle(cornerRadius: CGFloat = NebliiRadius.card) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return self
            .background(NebliiColor.elevatedSurface, in: shape)
            .overlay(shape.strokeBorder(NebliiColor.divider, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 3)
    }
}
