import SwiftUI

/// Editorial Timeline "Needs your OK" interactive approval card for a `LiviiProposedWorkspacePlan`.
public struct AICompanionChangePlanCard: View {
    public let plan: LiviiProposedWorkspacePlan
    public let isCompact: Bool
    public let canUndo: Bool
    public let onToggleOperation: (UUID) -> Void
    public let onApply: () -> Void
    public let onUndo: (() -> Void)?
    public let onDismiss: () -> Void

    public init(
        plan: LiviiProposedWorkspacePlan,
        isCompact: Bool = false,
        canUndo: Bool = false,
        onToggleOperation: @escaping (UUID) -> Void = { _ in },
        onApply: @escaping () -> Void = {},
        onUndo: (() -> Void)? = nil,
        onDismiss: @escaping () -> Void = {}
    ) {
        self.plan = plan
        self.isCompact = isCompact
        self.canUndo = canUndo
        self.onToggleOperation = onToggleOperation
        self.onApply = onApply
        self.onUndo = onUndo
        self.onDismiss = onDismiss
    }

    private var selectedCount: Int {
        plan.selectedOperations.count
    }

    private var hasDestructiveSelection: Bool {
        plan.selectedOperations.contains { $0.kind.isDestructive }
    }

    private var accentBarColor: Color {
        if plan.isApplied {
            return LiviiColor.success
        }
        return hasDestructiveSelection ? LiviiColor.destructive : LiviiColor.warmCream
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: LiviiRadius.routineCard, style: .continuous)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            headerRow
            operationsList
            footerRow
        }
        .padding(.vertical, LiviiSpacing.md)
        .padding(.leading, LiviiSpacing.md + 3)
        .padding(.trailing, LiviiSpacing.md)
        .background(cardShape.fill(LiviiColor.elevatedSurface))
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(accentBarColor)
                .frame(width: 2.5)
        }
        .clipShape(cardShape)
        .overlay(
            cardShape.strokeBorder(
                hasDestructiveSelection && !plan.isApplied
                    ? LiviiColor.destructive.opacity(0.45)
                    : LiviiColor.hairlineBorder,
                lineWidth: 1
            )
        )
    }

    private var headerRow: some View {
        let count = plan.operations.count
        let noun = count == 1 ? "change" : "changes"
        let statusPrefix = plan.isApplied ? "Applied" : "Needs your OK"
        return VStack(alignment: .leading, spacing: 3) {
            Text("\(statusPrefix) · \(count) \(noun)")
                .font(LiviiTypography.microLabel)
                .tracking(0.5)
                .foregroundStyle(
                    plan.isApplied
                        ? LiviiColor.success
                        : (hasDestructiveSelection ? LiviiColor.destructive : LiviiColor.secondaryInk)
                )

            if !plan.planTitle.isEmpty {
                Text(plan.planTitle)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(2)
            }
        }
    }

    @ViewBuilder
    private var operationsList: some View {
        let items = plan.operations
        let listContent = VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                operationRow(item)
                if index < items.count - 1 {
                    Rectangle()
                        .fill(LiviiColor.divider)
                        .frame(height: 1)
                }
            }
        }
        if isCompact && items.count > 4 {
            ScrollView {
                listContent
            }
            .frame(maxHeight: 200)
        } else {
            listContent
        }
    }

    private func operationRow(_ item: LiviiWorkspaceChangeItem) -> some View {
        Button {
            guard !plan.isApplied else { return }
            onToggleOperation(item.id)
        } label: {
            HStack(alignment: .center, spacing: LiviiSpacing.xs) {
                Image(systemName: item.isSelected ? "checkmark" : "circle")
                    .font(.system(size: item.isSelected ? 12 : 14, weight: .bold))
                    .foregroundStyle(rowCheckColor(for: item))
                    .frame(width: 18, alignment: .center)
                    .accessibilityHidden(true)

                rowLabelText(for: item)

                Spacer(minLength: 0)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .opacity(item.isSelected ? 1.0 : 0.48)
        }
        .buttonStyle(.plain)
        .disabled(plan.isApplied)
        .accessibilityLabel("\(item.kind.badgeLabel): \(item.displayTitle)")
        .accessibilityValue(item.isSelected ? "Selected" : "Not selected")
    }

    private func rowCheckColor(for item: LiviiWorkspaceChangeItem) -> Color {
        guard item.isSelected else {
            return LiviiColor.secondaryInk.opacity(0.6)
        }
        if item.kind.isDestructive {
            return LiviiColor.destructive
        }
        if item.kind == .completeTask {
            return LiviiColor.success
        }
        return LiviiColor.warmCream
    }

    @ViewBuilder
    private func rowLabelText(for item: LiviiWorkspaceChangeItem) -> some View {
        let titleColor = item.isSelected ? LiviiColor.primaryInk : LiviiColor.secondaryInk
        let diffColor = item.kind.isDestructive ? LiviiColor.destructive.opacity(0.9) : LiviiColor.secondaryInk

        if let diff = item.diffSubtitle, !diff.isEmpty {
            (
                Text(item.displayTitle)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(titleColor)
                + Text(" · \(diff)")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(diffColor)
            )
            .lineLimit(2)
        } else {
            Text(item.displayTitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(titleColor)
                .lineLimit(2)
        }
    }

    @ViewBuilder
    private var footerRow: some View {
        if plan.isApplied {
            HStack(spacing: LiviiSpacing.xs) {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Changes applied")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(LiviiColor.success)

                Spacer(minLength: 0)

                if canUndo, let onUndo {
                    Button(action: onUndo) {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 12, weight: .semibold))
                            Text("Undo")
                                .font(.system(size: 13, weight: .semibold))
                        }
                        .foregroundStyle(LiviiColor.primaryInk)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 34)
                        .background(Capsule().fill(LiviiColor.oledElevated))
                        .overlay(Capsule().strokeBorder(LiviiColor.controlBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Undo applied changes")
                }
            }
            .padding(.top, 2)
        } else {
            HStack(spacing: LiviiSpacing.sm) {
                Button("Dismiss", action: onDismiss)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .frame(minHeight: 38)
                    .buttonStyle(.plain)
                    .accessibilityLabel("Dismiss proposed changes")

                Spacer(minLength: 0)

                Button(action: onApply) {
                    HStack(spacing: 6) {
                        if hasDestructiveSelection {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 12, weight: .bold))
                                .accessibilityHidden(true)
                        }

                        Text("Apply (\(selectedCount))")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .foregroundStyle(hasDestructiveSelection ? Color.white : LiviiColor.invertedInk)
                    .padding(.horizontal, 18)
                    .frame(minHeight: 38)
                    .background(
                        Capsule().fill(
                            hasDestructiveSelection ? LiviiColor.destructive : LiviiColor.warmCream
                        )
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(selectedCount == 0)
                .opacity(selectedCount == 0 ? 0.45 : 1.0)
                .accessibilityLabel("Apply \(selectedCount) selected workspace changes")
            }
            .padding(.top, 2)
        }
    }
}
