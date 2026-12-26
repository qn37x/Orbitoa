import SwiftData
import SwiftUI

/// Animated multi-bar sound-wave visualizer for the global hold-to-speak voice action bar.
public struct NebliiSoundWaveView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public let isActive: Bool
    public let isThinking: Bool
    public let barCount: Int

    public init(isActive: Bool, isThinking: Bool = false, barCount: Int = 18) {
        self.isActive = isActive
        self.isThinking = isThinking
        self.barCount = max(6, barCount)
    }

    public var body: some View {
        if reduceMotion || (!isActive && !isThinking) {
            staticWaveRow
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let elapsed = context.date.timeIntervalSinceReferenceDate
                waveRow(phase: elapsed)
            }
        }
    }

    private var staticWaveRow: some View {
        HStack(spacing: 3.5) {
            ForEach(0..<barCount, id: \.self) { index in
                let normalized = abs(Double(index) - Double(barCount - 1) / 2.0) / Double(barCount)
                let height: CGFloat = isActive ? CGFloat(24.0 - normalized * 24.0) : 6
                Capsule()
                    .fill(barColor)
                    .frame(width: 3, height: max(5, height))
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }

    private func waveRow(phase: TimeInterval) -> some View {
        HStack(spacing: 3.5) {
            ForEach(0..<barCount, id: \.self) { index in
                let centerDistance = abs(Double(index) - Double(barCount - 1) / 2.0) / Double(barCount / 2)
                let envelope = max(0.28, 1.0 - centerDistance * 0.65)
                let speed = isThinking ? 3.2 : 6.4
                let primary = sin(phase * speed + Double(index) * 0.65)
                let secondary = cos(phase * (speed * 0.62) - Double(index) * 0.4)
                let amplitude = (0.5 + 0.35 * primary + 0.15 * secondary) * envelope
                let height = max(5, CGFloat(6 + amplitude * (isThinking ? 16 : 22)))
                Capsule()
                    .fill(barColor.opacity(0.65 + 0.35 * envelope))
                    .frame(width: 3, height: height)
            }
        }
        .frame(height: 28)
        .accessibilityHidden(true)
    }

    private var barColor: Color {
        isThinking ? NebliiColor.warmCream : NebliiColor.cosmicLatte
    }
}

/// Native iOS 26 Liquid Glass bottom voice bar that morphs from the bottom-right assistant orb.
public struct NebliiVoiceActionBarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.modelContext) private var modelContext

    @Bindable public var controller: NebliiQuickVoiceController
    public let morphNamespace: Namespace.ID?
    public let morphID: String
    public let onOpenInChat: () -> Void
    public let onDismiss: () -> Void

    public init(
        controller: NebliiQuickVoiceController,
        morphNamespace: Namespace.ID? = nil,
        morphID: String = "neblii-voice-bar",
        onOpenInChat: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void = {}
    ) {
        self.controller = controller
        self.morphNamespace = morphNamespace
        self.morphID = morphID
        self.onOpenInChat = onOpenInChat
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: NebliiSpacing.sm) {
            previewSection
                .transition(
                    reduceMotion
                        ? .opacity
                        : .move(edge: .bottom).combined(with: .opacity)
                )

            morphableVoiceBar
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private var previewSection: some View {
        if let plan = controller.proposedWorkspacePlan, !plan.operations.isEmpty {
            VStack(alignment: .trailing, spacing: NebliiSpacing.xs) {
                AICompanionChangePlanCard(
                    plan: plan,
                    isCompact: true,
                    canUndo: controller.canUndo,
                    onToggleOperation: { opID in controller.toggleOperation(id: opID) },
                    onApply: { controller.applyProposedPlan(in: modelContext) },
                    onUndo: { controller.undoLastAppliedPlan(in: modelContext) },
                    onDismiss: onDismiss
                )

                openInChatPill
            }
        } else if case .error(let message) = controller.phase {
            compactMessageCard(
                icon: "exclamationmark.triangle.fill",
                tint: NebliiColor.destructive,
                text: message,
                showOpenInChat: false
            )
        } else if controller.phase == .preview && !controller.replyText.isEmpty {
            compactMessageCard(
                icon: "sparkles",
                tint: NebliiColor.cosmicLatte,
                text: controller.replyText,
                showOpenInChat: true
            )
        }
    }

    private func compactMessageCard(
        icon: String,
        tint: Color,
        text: String,
        showOpenInChat: Bool
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            HStack(alignment: .top, spacing: NebliiSpacing.sm) {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .padding(.top, 2)
                    .accessibilityHidden(true)

                Text(text)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }

            if showOpenInChat {
                HStack {
                    Spacer()
                    openInChatPill
                }
            }
        }
        .padding(NebliiSpacing.md)
        .background(reduceTransparency ? NebliiColor.oledSurface : .clear, in: shape)
        .glassEffect(reduceTransparency ? .identity : .regular, in: shape)
    }

    private var openInChatPill: some View {
        Button(action: onOpenInChat) {
            Label("Open in Chat", systemImage: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 13, weight: .semibold))
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .foregroundStyle(NebliiColor.primaryInk)
        .accessibilityLabel("Open conversation in Neblii AI chat")
    }

    @ViewBuilder
    private var morphableVoiceBar: some View {
        if let morphNamespace {
            bottomVoiceBar
                .glassEffectID(morphID, in: morphNamespace)
                .glassEffectTransition(reduceMotion ? .identity : .matchedGeometry)
        } else {
            bottomVoiceBar
        }
    }

    private var bottomVoiceBar: some View {
        let barGlass: Glass = controller.isListening
            ? .regular.tint(NebliiColor.cosmicLatte.opacity(0.08))
            : .regular
        return HStack(spacing: NebliiSpacing.sm) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .foregroundStyle(NebliiColor.secondaryInk)
            .accessibilityLabel("Close voice bar")

            VStack(alignment: .leading, spacing: 3) {
                NebliiSoundWaveView(
                    isActive: controller.isListening,
                    isThinking: controller.isThinking,
                    barCount: 20
                )
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(barSubtitle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .lineLimit(2)
            }
            .transition(
                reduceMotion
                    ? .opacity
                    : .opacity.combined(with: .move(edge: .trailing))
            )

            trailingActionButton
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 62)
        .background(reduceTransparency ? NebliiColor.oledSurface : .clear, in: Capsule())
        .glassEffect(reduceTransparency ? .identity : barGlass, in: .capsule)
    }

    private var barSubtitle: String {
        let trimmed = controller.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        switch controller.phase {
        case .listening:
            return trimmed.isEmpty
                ? "Listening… ask to move tasks, edit lists, or add subtasks"
                : trimmed
        case .thinking:
            return trimmed.isEmpty ? "Neblii is organizing your workspace…" : trimmed
        case .preview:
            return trimmed.isEmpty ? "Review your changes above" : trimmed
        case .applied:
            return controller.statusBanner ?? "Changes applied"
        case .error:
            return "Tap the mic to try again"
        case .idle:
            return "Hold or tap mic to speak"
        }
    }

    @ViewBuilder
    private var trailingActionButton: some View {
        if controller.isListening {
            Button {
                controller.stopAndSubmit(in: modelContext)
            } label: {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .tint(NebliiColor.cosmicLatte)
            .accessibilityLabel("Send voice command")
        } else if controller.isThinking {
            ProgressView()
                .tint(NebliiColor.cosmicLatte)
                .frame(width: 44, height: 44)
        } else {
            Button {
                controller.startListening()
            } label: {
                Image(systemName: "mic.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.circle)
            .tint(NebliiColor.cosmicLatte)
            .accessibilityLabel("Speak a new command")
        }
    }
}
