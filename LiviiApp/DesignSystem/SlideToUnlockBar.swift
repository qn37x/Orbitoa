import SwiftUI

/// Pure calculation helpers for `SlideToUnlockBar` state and threshold logic.
public enum SlideToUnlockLogic {
    /// Normalizes a horizontal drag offset into `0...1` across `maxTravel`.
    public static func progress(offset: CGFloat, maxTravel: CGFloat) -> Double {
        guard offset.isFinite, maxTravel.isFinite, maxTravel > 0 else { return 0.0 }
        let raw = Double(offset / maxTravel)
        guard raw.isFinite else { return 0.0 }
        return min(max(raw, 0.0), 1.0)
    }

    /// Returns `true` when normalized slide progress meets or exceeds `threshold`.
    public static func shouldUnlock(progress: Double, threshold: Double = 0.85) -> Bool {
        guard progress.isFinite, threshold.isFinite else { return false }
        return progress >= threshold
    }
}

/// Interactive Cosmic Latte capsule slider with 1pt Grok Bot hairline border and VoiceOver support.
public struct SlideToUnlockBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragOffset: CGFloat = 0
    @State private var hasUnlocked = false

    public let title: String
    public let onUnlock: () -> Void

    private let barHeight: CGFloat = 60
    private let thumbSize: CGFloat = 52
    private let paddingInset: CGFloat = 4

    public init(title: String, onUnlock: @escaping () -> Void) {
        self.title = title
        self.onUnlock = onUnlock
    }

    public var body: some View {
        GeometryReader { proxy in
            let maxTravel = max(0, proxy.size.width - thumbSize - (paddingInset * 2))
            let currentOffset = min(max(dragOffset, 0), maxTravel)
            let progress = SlideToUnlockLogic.progress(offset: currentOffset, maxTravel: maxTravel)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LiviiColor.elevatedSurface)
                    .overlay(
                        Capsule()
                            .strokeBorder(LiviiColor.controlBorder, lineWidth: 1)
                    )

                Text(title)
                    .font(LiviiTypography.ctaLabel)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .opacity(max(0.15, 1.0 - (progress * 1.15)))
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, thumbSize + LiviiSpacing.sm)
                    .lineLimit(1)

                Circle()
                    .fill(LiviiColor.cosmicLatte)
                    .frame(width: thumbSize, height: thumbSize)
                    .overlay(
                        Circle()
                            .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
                    )
                    .overlay(
                        Image(systemName: hasUnlocked ? "checkmark" : "arrow.right")
                            .font(.system(.body, weight: .bold))
                            .foregroundStyle(LiviiColor.cosmicLatteInk)
                    )
                    .offset(x: paddingInset + currentOffset)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard !hasUnlocked else { return }
                                dragOffset = min(max(value.translation.width, 0), maxTravel)
                            }
                            .onEnded { _ in
                                guard !hasUnlocked else { return }
                                let finalProgress = SlideToUnlockLogic.progress(
                                    offset: dragOffset,
                                    maxTravel: maxTravel
                                )
                                if SlideToUnlockLogic.shouldUnlock(progress: finalProgress) {
                                    completeUnlock(maxTravel: maxTravel)
                                } else {
                                    resetThumb()
                                }
                            }
                    )
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
            .accessibilityHint("Double tap or drag right to complete")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                guard !hasUnlocked else { return }
                completeUnlock(maxTravel: maxTravel)
            }
        }
        .frame(height: barHeight)
    }

    private func completeUnlock(maxTravel: CGFloat) {
        hasUnlocked = true
        if reduceMotion {
            dragOffset = maxTravel
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                dragOffset = maxTravel
            }
        }
        onUnlock()
    }

    private func resetThumb() {
        if reduceMotion {
            dragOffset = 0
        } else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                dragOffset = 0
            }
        }
    }
}
