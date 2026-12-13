import SwiftUI

/// Read-only visual timeline step row used inside `RoutineDetailView`.
public struct RoutineStepRowView: View {
    public let stepNumber: Int
    public let emoji: String
    public let title: String
    public let durationMinutes: Int
    public let badgeColor: YolloaBadgeColor
    public let scheduledTimeRange: String?
    public let isLast: Bool

    public init(
        stepNumber: Int,
        emoji: String,
        title: String,
        durationMinutes: Int,
        badgeColor: YolloaBadgeColor,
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
        HStack(alignment: .top, spacing: YolloaSpacing.sm) {
            timelineTrack
            stepCard
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var timelineTrack: some View {
        VStack(spacing: 4) {
            Text("\(stepNumber)")
                .font(YolloaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(YolloaColor.periwinkleAccent)
                .frame(width: 26, height: 26)
                .background(YolloaColor.lavenderSurface, in: Circle())

            if !isLast {
                Rectangle()
                    .fill(YolloaColor.divider)
                    .frame(width: 2)
                    .frame(minHeight: 28, maxHeight: .infinity)
            }
        }
        .padding(.top, YolloaSpacing.xs)
        .accessibilityHidden(true)
    }

    private var stepCard: some View {
        HStack(spacing: YolloaSpacing.sm) {
            YolloaIconBadge(icon: emoji, color: badgeColor, size: 40)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .multilineTextAlignment(.leading)

                if let scheduledTimeRange {
                    Text(scheduledTimeRange)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
            }

            Spacer(minLength: YolloaSpacing.xs)

            Text(RoutinesCatalogEngine.formatDuration(durationMinutes))
                .font(YolloaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.sm)
                .padding(.vertical, 6)
                .background(YolloaColor.lavenderSurface, in: Capsule())
        }
        .padding(YolloaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .yolloaCardStyle(cornerRadius: YolloaRadius.md)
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
    public let badgeColor: YolloaBadgeColor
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
        badgeColor: YolloaBadgeColor,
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            headerControls
            titleAndEmojiRow
            durationControls
        }
        .padding(YolloaSpacing.sm)
        .yolloaCardStyle(cornerRadius: YolloaRadius.md)
    }

    private var headerControls: some View {
        HStack(spacing: YolloaSpacing.xs) {
            Text("STEP \(stepNumber)")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.periwinkleAccent)

            Spacer()

            Button(action: onMoveUp) {
                Image(systemName: "arrow.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canMoveUp ? YolloaColor.primaryInk : YolloaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canMoveUp)
            .accessibilityLabel("Move step \(stepNumber) up")

            Button(action: onMoveDown) {
                Image(systemName: "arrow.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canMoveDown ? YolloaColor.primaryInk : YolloaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canMoveDown)
            .accessibilityLabel("Move step \(stepNumber) down")

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(canDelete ? YolloaColor.destructive : YolloaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .disabled(!canDelete)
            .accessibilityLabel("Delete step \(stepNumber)")
        }
    }

    private var titleAndEmojiRow: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Menu {
                ForEach(Self.stepEmojis, id: \.self) { candidate in
                    Button(candidate) {
                        step.emoji = candidate
                    }
                }
            } label: {
                YolloaIconBadge(icon: step.emoji, color: badgeColor, size: 44)
            }
            .accessibilityLabel("Change step \(stepNumber) icon")
            .accessibilityValue(step.emoji)

            TextField("Step name", text: $step.title)
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    YolloaColor.canvas,
                    in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                )
                .accessibilityLabel("Step \(stepNumber) title")
        }
    }

    private var durationControls: some View {
        HStack(spacing: YolloaSpacing.xs) {
            Text("Duration")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)

            Spacer()

            durationButton(label: "-5m", delta: -5, isEnabled: step.durationMinutes > 1)
            durationButton(label: "-1m", delta: -1, isEnabled: step.durationMinutes > 1)

            Text("\(max(1, step.durationMinutes)) min")
                .font(YolloaTypography.cardTitle)
                .monospacedDigit()
                .foregroundStyle(YolloaColor.primaryInk)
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
                .font(YolloaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(isEnabled ? YolloaColor.primaryInk : YolloaColor.tertiaryInk)
                .frame(minWidth: 44, minHeight: 44)
                .background(YolloaColor.lavenderSurface, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel("Adjust step \(stepNumber) duration by \(label)")
    }
}
