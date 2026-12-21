import SwiftUI

/// Read-only visual timeline step row used inside `RoutineDetailView`.
public struct RoutineStepRowView: View {
    public let stepNumber: Int
    public let emoji: String
    public let title: String
    public let durationMinutes: Int
    public let badgeColor: NebliiBadgeColor
    public let scheduledTimeRange: String?
    public let isLast: Bool

    public init(
        stepNumber: Int,
        emoji: String,
        title: String,
        durationMinutes: Int,
        badgeColor: NebliiBadgeColor,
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
        HStack(alignment: .top, spacing: NebliiSpacing.sm) {
            timelineTrack
            stepCard
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var timelineTrack: some View {
        VStack(spacing: 4) {
            Text("\(stepNumber)")
                .font(NebliiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(NebliiColor.periwinkleAccent)
                .frame(width: 26, height: 26)
                .background(NebliiColor.lavenderSurface, in: Circle())

            if !isLast {
                Rectangle()
                    .fill(NebliiColor.divider)
                    .frame(width: 2)
                    .frame(minHeight: 28, maxHeight: .infinity)
            }
        }
        .padding(.top, NebliiSpacing.xs)
        .accessibilityHidden(true)
    }

    private var stepCard: some View {
        HStack(spacing: NebliiSpacing.sm) {
            NebliiIconBadge(icon: emoji, color: badgeColor, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .multilineTextAlignment(.leading)

                if let scheduledTimeRange {
                    Text(scheduledTimeRange)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }

            Spacer(minLength: NebliiSpacing.xs)

            Text(RoutinesCatalogEngine.formatDuration(durationMinutes))
                .font(NebliiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.sm)
                .padding(.vertical, 6)
                .background(NebliiColor.lavenderSurface, in: Capsule())
        }
        .padding(NebliiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nebliiCardStyle(cornerRadius: NebliiRadius.md)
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
    public let badgeColor: NebliiBadgeColor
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
        badgeColor: NebliiBadgeColor,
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
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            headerControls
            titleAndEmojiRow
            durationControls
        }
        .padding(NebliiSpacing.sm)
        .nebliiCardStyle(cornerRadius: NebliiRadius.md)
    }

    private var headerControls: some View {
        HStack(spacing: NebliiSpacing.xs) {
            Text("STEP \(stepNumber)")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.periwinkleAccent)

            Spacer()

            Button(action: onMoveUp) {
                Image(systemName: "arrow.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canMoveUp ? NebliiColor.primaryInk : NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canMoveUp)
            .accessibilityLabel("Move step \(stepNumber) up")

            Button(action: onMoveDown) {
                Image(systemName: "arrow.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canMoveDown ? NebliiColor.primaryInk : NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canMoveDown)
            .accessibilityLabel("Move step \(stepNumber) down")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canDelete ? NebliiColor.destructive : NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canDelete)
            .accessibilityLabel("Delete step \(stepNumber)")
        }
    }

    private var titleAndEmojiRow: some View {
        HStack(spacing: NebliiSpacing.sm) {
            Menu {
                ForEach(Self.stepEmojis, id: \.self) { candidate in
                    Button(candidate) {
                        step.emoji = candidate
                    }
                }
            } label: {
                NebliiIconBadge(icon: step.emoji, color: badgeColor, size: 44)
            }
            .accessibilityLabel("Change step \(stepNumber) icon")
            .accessibilityValue(step.emoji)

            TextField("Step name", text: $step.title)
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    NebliiColor.canvas,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Step \(stepNumber) title")
        }
    }

    private var durationControls: some View {
        HStack(spacing: NebliiSpacing.xs) {
            Text("Duration")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)

            Spacer()

            durationButton(label: "-5m", delta: -5, isEnabled: step.durationMinutes > 1)
            durationButton(label: "-1m", delta: -1, isEnabled: step.durationMinutes > 1)

            Text("\(max(1, step.durationMinutes)) min")
                .font(NebliiTypography.cardTitle)
                .monospacedDigit()
                .foregroundStyle(NebliiColor.primaryInk)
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
                .font(NebliiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(isEnabled ? NebliiColor.primaryInk : NebliiColor.tertiaryInk)
                .frame(minWidth: 44, minHeight: 44)
                .background(NebliiColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel("Adjust step \(stepNumber) duration by \(label)")
    }
}
