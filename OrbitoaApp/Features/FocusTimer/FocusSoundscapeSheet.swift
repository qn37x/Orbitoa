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
            .fill(OrbitoaColor.periwinkleAccent)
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
                VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
                    Text("Ambient soundscapes help anchor attention gently without sudden transitions.")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .padding(.bottom, OrbitoaSpacing.xs)

                    ForEach(SoundscapeKind.allCases) { kind in
                        soundscapeRow(for: kind)
                    }
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas)
            .navigationTitle("Soundscape")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(OrbitoaTypography.ctaLabel)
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
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaIconBadge(
                    icon: kind.systemImage,
                    isSystemImage: true,
                    color: isSelected ? .lavender : .cream,
                    size: 44
                )

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(kind.displayName)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text(kind.subtitle)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: OrbitoaSpacing.xs)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(OrbitoaSpacing.sm)
            .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .fill(isSelected ? OrbitoaColor.lavenderSurface : OrbitoaColor.elevatedSurface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.divider,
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
