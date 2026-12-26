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

/// Full-width bottom voice action bar deployed by holding the LLM orb icon in the tab bar.
public struct NebliiVoiceActionBarView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.modelContext) private var modelContext

    @Bindable public var controller: NebliiQuickVoiceController
    public let onOpenInChat: () -> Void
    public let onDismiss: () -> Void

    public init(
        controller: NebliiQuickVoiceController,
        onOpenInChat: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void = {}
    ) {
        self.controller = controller
        self.onOpenInChat = onOpenInChat
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: NebliiSpacing.sm) {
            previewSection
            bottomVoiceBar
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.bottom, NebliiSpacing.sm)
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
        .background(shape.fill(NebliiColor.oledSurface))
        .overlay(shape.strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
    }

    private var openInChatPill: some View {
        Button(action: onOpenInChat) {
            HStack(spacing: 5) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 12, weight: .semibold))
                Text("Open in Chat")
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(NebliiColor.primaryInk)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(NebliiColor.oledElevated))
            .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open conversation in Neblii AI chat")
    }

    private var bottomVoiceBar: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)
        return HStack(spacing: NebliiSpacing.sm) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(NebliiColor.oledElevated))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close voice bar")

            VStack(alignment: .leading, spacing: 4) {
                NebliiSoundWaveView(
                    isActive: controller.isListening,
                    isThinking: controller.isThinking,
                    barCount: 18
                )
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(barSubtitle)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .lineLimit(2)
            }

            trailingActionButton
        }
        .padding(.horizontal, NebliiSpacing.sm)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background {
            if reduceTransparency {
                shape.fill(NebliiColor.oledSurface)
            } else {
                shape.fill(.ultraThinMaterial)
                    .overlay(shape.fill(NebliiColor.oledSurface.opacity(0.65)))
            }
        }
        .overlay(
            shape.strokeBorder(
                controller.isListening ? NebliiColor.cosmicLatte.opacity(0.55) : NebliiColor.hairlineBorder,
                lineWidth: 1
            )
        )
        .shadow(color: Color.black.opacity(0.45), radius: 18, y: 8)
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
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(NebliiColor.cosmicLatte))
            }
            .buttonStyle(.plain)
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
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(NebliiColor.cosmicLatte))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Speak a new command")
        }
    }
}
