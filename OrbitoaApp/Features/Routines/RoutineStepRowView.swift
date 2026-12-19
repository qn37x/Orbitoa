import SwiftUI

/// Read-only visual timeline step row used inside `RoutineDetailView`.
public struct RoutineStepRowView: View {
    public let stepNumber: Int
    public let emoji: String
    public let title: String
    public let durationMinutes: Int
    public let badgeColor: OrbitoaBadgeColor
    public let scheduledTimeRange: String?
    public let isLast: Bool

    public init(
        stepNumber: Int,
        emoji: String,
        title: String,
        durationMinutes: Int,
        badgeColor: OrbitoaBadgeColor,
        scheduledTimeRange: String? = nil,
        isLast: Bool = false
    ) {
        self.stepNumber = stepNumber
        self.emoji = emoji
        self.title = title
        self.durationMinutes = max(1, durationMinutes)
        self.badgeColor = badgeColor
        self.scheduledTimeRange = scheduledTimeRange
        self.isLast = isLast
    }

    public var body: some View {
        HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
            timelineTrack
            stepCard
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var timelineTrack: some View {
        VStack(spacing: 4) {
            Text("\(stepNumber)")
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                .frame(width: 26, height: 26)
                .background(OrbitoaColor.lavenderSurface, in: Circle())

            if !isLast {
                Rectangle()
                    .fill(OrbitoaColor.divider)
                    .frame(width: 2)
                    .frame(minHeight: 28, maxHeight: .infinity)
            }
        }
        .padding(.top, OrbitoaSpacing.xs)
        .accessibilityHidden(true)
    }

    private var stepCard: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaIconBadge(icon: emoji, color: badgeColor, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .multilineTextAlignment(.leading)

                if let scheduledTimeRange {
                    Text(scheduledTimeRange)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }

            Spacer(minLength: OrbitoaSpacing.xs)

            Text(RoutinesCatalogEngine.formatDuration(durationMinutes))
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .padding(.vertical, 6)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
        }
        .padding(OrbitoaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle(cornerRadius: OrbitoaRadius.md)
    }

    private var accessibilitySummary: String {
        let durationText = "\(durationMinutes) minutes"
        if let scheduledTimeRange {
            return "Step \(stepNumber): \(title), \(durationText), \(scheduledTimeRange)"
        }
        return "Step \(stepNumber): \(title), \(durationText)"
    }
}

/// Interactive step editor row used inside `RoutineEditorView`.
public struct RoutineStepEditorRowView: View {
    @Binding public var step: RoutineStepDraft
    public let stepNumber: Int
    public let badgeColor: OrbitoaBadgeColor
    public let canMoveUp: Bool
    public let canMoveDown: Bool
    public let canDelete: Bool
    public let onMoveUp: () -> Void
    public let onMoveDown: () -> Void
    public let onDelete: () -> Void

    private static let stepEmojis = ["🔹", "💧", "🧘", "📝", "☕️", "🧹", "🎵", "⏱️", "📖", "🧠", "✨"]

    public init(
        step: Binding<RoutineStepDraft>,
        stepNumber: Int,
        badgeColor: OrbitoaBadgeColor,
        canMoveUp: Bool,
        canMoveDown: Bool,
        canDelete: Bool,
        onMoveUp: @escaping () -> Void,
        onMoveDown: @escaping () -> Void,
        onDelete: @escaping () -> Void
    ) {
        self._step = step
        self.stepNumber = stepNumber
        self.badgeColor = badgeColor
        self.canMoveUp = canMoveUp
        self.canMoveDown = canMoveDown
        self.canDelete = canDelete
        self.onMoveUp = onMoveUp
        self.onMoveDown = onMoveDown
        self.onDelete = onDelete
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            headerControls
            titleAndEmojiRow
            durationControls
        }
        .padding(OrbitoaSpacing.sm)
        .orbitoaCardStyle(cornerRadius: OrbitoaRadius.md)
    }

    private var headerControls: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Text("STEP \(stepNumber)")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.periwinkleAccent)

            Spacer()

            Button(action: onMoveUp) {
                Image(systemName: "arrow.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canMoveUp ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canMoveUp)
            .accessibilityLabel("Move step \(stepNumber) up")

            Button(action: onMoveDown) {
                Image(systemName: "arrow.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canMoveDown ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canMoveDown)
            .accessibilityLabel("Move step \(stepNumber) down")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canDelete ? OrbitoaColor.destructive : OrbitoaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canDelete)
            .accessibilityLabel("Delete step \(stepNumber)")
        }
    }

    private var titleAndEmojiRow: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Menu {
                ForEach(Self.stepEmojis, id: \.self) { candidate in
                    Button(candidate) {
                        step.emoji = candidate
                    }
                }
            } label: {
                OrbitoaIconBadge(icon: step.emoji, color: badgeColor, size: 44)
            }
            .accessibilityLabel("Change step \(stepNumber) icon")
            .accessibilityValue(step.emoji)

            TextField("Step name", text: $step.title)
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    OrbitoaColor.canvas,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Step \(stepNumber) title")
        }
    }

    private var durationControls: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Text("Duration")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            Spacer()

            durationButton(label: "-5m", delta: -5, isEnabled: step.durationMinutes > 1)
            durationButton(label: "-1m", delta: -1, isEnabled: step.durationMinutes > 1)

            Text("\(max(1, step.durationMinutes)) min")
                .font(OrbitoaTypography.cardTitle)
                .monospacedDigit()
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(minWidth: 58)
                .accessibilityLabel("Step duration \(max(1, step.durationMinutes)) minutes")

            durationButton(label: "+1m", delta: 1, isEnabled: true)
            durationButton(label: "+5m", delta: 5, isEnabled: true)
        }
    }

    private func durationButton(label: String, delta: Int, isEnabled: Bool) -> some View {
        Button {
            step.durationMinutes = max(1, step.durationMinutes + delta)
        } label: {
            Text(label)
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(isEnabled ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk)
                .frame(minWidth: 44, minHeight: 44)
                .background(OrbitoaColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel("Adjust step \(stepNumber) duration by \(label)")
    }
}
