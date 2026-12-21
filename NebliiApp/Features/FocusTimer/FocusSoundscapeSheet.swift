import SwiftUI

/// Animated 3-bar periwinkle audio equalizer respecting `accessibilityReduceMotion`.
public struct FocusEqualizerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    public let isAnimating: Bool

    public init(isAnimating: Bool) {
        self.isAnimating = isAnimating
    }

    public var body: some View {
        let shouldAnimate = isAnimating && !reduceMotion
        HStack(alignment: .center, spacing: 2.5) {
            equalizerBar(
                height: shouldAnimate && isPulsing ? 12 : 7,
                delay: 0.0,
                shouldAnimate: shouldAnimate
            )
            equalizerBar(
                height: shouldAnimate && isPulsing ? 7 : 14,
                delay: 0.14,
                shouldAnimate: shouldAnimate
            )
            equalizerBar(
                height: shouldAnimate && isPulsing ? 11 : 8,
                delay: 0.28,
                shouldAnimate: shouldAnimate
            )
        }
        .frame(width: 14, height: 14)
        .onAppear {
            syncAnimationState()
        }
        .onChange(of: isAnimating) { _, _ in
            syncAnimationState()
        }
        .onChange(of: reduceMotion) { _, _ in
            syncAnimationState()
        }
        .accessibilityHidden(true)
    }

    private func equalizerBar(height: CGFloat, delay: Double, shouldAnimate: Bool) -> some View {
        Capsule()
            .fill(NebliiColor.periwinkleAccent)
            .frame(width: 3, height: height)
            .animation(
                shouldAnimate
                    ? .easeInOut(duration: 0.55).repeatForever(autoreverses: true).delay(delay)
                    : nil,
                value: isPulsing
            )
    }

    private func syncAnimationState() {
        isPulsing = isAnimating && !reduceMotion
    }
}

/// Sheet allowing the user to pick an ambient soundscape for focus sessions.
public struct FocusSoundscapeSheet: View {
    @Environment(\.dismiss) private var dismiss

    public let selectedSoundscape: SoundscapeKind
    public let onSelect: (SoundscapeKind) -> Void

    public init(
        selectedSoundscape: SoundscapeKind,
        onSelect: @escaping (SoundscapeKind) -> Void
    ) {
        self.selectedSoundscape = selectedSoundscape
        self.onSelect = onSelect
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
                    Text("Ambient soundscapes help anchor attention gently without sudden transitions.")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .padding(.bottom, NebliiSpacing.xs)

                    ForEach(SoundscapeKind.allCases) { kind in
                        soundscapeRow(for: kind)
                    }
                }
                .padding(NebliiSpacing.md)
            }
            .background(NebliiColor.canvas)
            .navigationTitle("Soundscape")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(NebliiTypography.ctaLabel)
                }
            }
        }
    }

    private func soundscapeRow(for kind: SoundscapeKind) -> some View {
        let isSelected = kind == selectedSoundscape
        return Button {
            onSelect(kind)
            dismiss()
        } label: {
            HStack(spacing: NebliiSpacing.md) {
                NebliiIconBadge(
                    icon: kind.systemImage,
                    isSystemImage: true,
                    color: isSelected ? .lavender : .cream,
                    size: 44
                )

                VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                    Text(kind.displayName)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(kind.subtitle)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: NebliiSpacing.xs)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(NebliiColor.periwinkleAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(NebliiSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .fill(isSelected ? NebliiColor.lavenderSurface : NebliiColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(kind.displayName), \(kind.subtitle)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint("Selects \(kind.displayName) soundscape")
    }
}
