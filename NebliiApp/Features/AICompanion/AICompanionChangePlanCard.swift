import SwiftUI

/// Interactive review card for a `NebliiProposedWorkspacePlan` showing before/after diffs, checkboxes, Apply, and Undo.
public struct AICompanionChangePlanCard: View {
    public let plan: NebliiProposedWorkspacePlan
    public let isCompact: Bool
    public let canUndo: Bool
    public let onToggleOperation: (UUID) -> Void
    public let onApply: () -> Void
    public let onUndo: (() -> Void)?
    public let onDismiss: () -> Void

    public init(
        plan: NebliiProposedWorkspacePlan,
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

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            headerRow
            operationsList
            footerRow
        }
        .padding(NebliiSpacing.md)
        .background(shape.fill(NebliiColor.oledSurface))
        .overlay(
            shape.strokeBorder(
                hasDestructiveSelection && !plan.isApplied
                    ? NebliiColor.destructive.opacity(0.45)
                    : NebliiColor.hairlineBorder,
                lineWidth: 1
            )
        )
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: NebliiSpacing.sm) {
            NebliiIconBadge(
                icon: plan.isApplied ? "checkmark.circle.fill" : "slider.horizontal.3",
                isSystemImage: true,
                color: plan.isApplied ? .mint : .cream,
                size: 38
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(plan.planTitle)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(2)

                Text(plan.summaryLine)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: 0)

            if !plan.isApplied {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .frame(width: 32, height: 32)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss proposed changes")
            }
        }
    }

    @ViewBuilder
    private var operationsList: some View {
        let listContent = VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            ForEach(plan.operations) { item in
                operationRow(item)
            }
        }
        if isCompact && plan.operations.count > 4 {
            ScrollView {
                listContent
            }
            .frame(maxHeight: 200)
        } else {
            listContent
        }
    }

    private func operationRow(_ item: NebliiWorkspaceChangeItem) -> some View {
        let tint = badgeTint(for: item.kind)
        return Button {
            guard !plan.isApplied else { return }
            onToggleOperation(item.id)
        } label: {
            HStack(alignment: .top, spacing: NebliiSpacing.xs) {
                Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(
                        item.isSelected
                            ? (item.kind.isDestructive ? NebliiColor.destructive : NebliiColor.cosmicLatte)
                            : NebliiColor.secondaryInk.opacity(0.6)
                    )
                    .padding(.top, 2)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(item.kind.badgeLabel)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(tint)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(tint.opacity(0.16)))

                        Text(item.displayTitle)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(
                                item.isSelected ? NebliiColor.primaryInk : NebliiColor.secondaryInk
                            )
                            .lineLimit(2)
                    }

                    if let diff = item.diffSubtitle {
                        Text(diff)
                            .font(NebliiTypography.caption)
                            .foregroundStyle(
                                item.kind.isDestructive ? NebliiColor.destructive.opacity(0.9) : NebliiColor.secondaryInk
                            )
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, NebliiSpacing.sm)
            .padding(.vertical, NebliiSpacing.xs)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        item.kind.isDestructive && item.isSelected
                            ? NebliiColor.destructive.opacity(0.10)
                            : NebliiColor.oledElevated
                    )
            )
            .opacity(item.isSelected ? 1.0 : 0.58)
        }
        .buttonStyle(.plain)
        .disabled(plan.isApplied)
        .accessibilityLabel("\(item.kind.badgeLabel): \(item.displayTitle)")
        .accessibilityValue(item.isSelected ? "Selected" : "Not selected")
    }

    @ViewBuilder
    private var footerRow: some View {
        if plan.isApplied {
            HStack(spacing: NebliiSpacing.xs) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(.subheadline, weight: .semibold))
                    Text("Changes applied")
                        .font(NebliiTypography.ctaLabel)
                }
                .foregroundStyle(NebliiColor.success)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(NebliiColor.success.opacity(0.16)))

                if canUndo, let onUndo {
                    Button(action: onUndo) {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(.subheadline, weight: .semibold))
                            Text("Undo")
                                .font(NebliiTypography.ctaLabel)
                        }
                        .foregroundStyle(NebliiColor.primaryInk)
                        .padding(.horizontal, NebliiSpacing.md)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(NebliiColor.oledElevated))
                        .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Undo applied changes")
                }
            }
        } else {
            Button(action: onApply) {
                HStack(spacing: NebliiSpacing.xs) {
                    Image(systemName: hasDestructiveSelection ? "exclamationmark.triangle.fill" : "checkmark")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text("Apply changes (\(selectedCount))")
                        .font(NebliiTypography.ctaLabel)
                }
                .foregroundStyle(
                    hasDestructiveSelection ? Color.white : NebliiColor.cosmicLatteInk
                )
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(
                    Capsule().fill(
                        hasDestructiveSelection ? NebliiColor.destructive : NebliiColor.cosmicLatte
                    )
                )
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)
            .opacity(selectedCount == 0 ? 0.45 : 1.0)
            .accessibilityLabel("Apply \(selectedCount) selected workspace changes")
        }
    }

    private func badgeTint(for kind: NebliiWorkspaceOperationKind) -> Color {
        switch kind {
        case .deleteTask, .deleteList:
            return NebliiColor.destructive
        case .createList, .createTask, .convertToRoutine:
            return NebliiColor.cosmicLatte
        case .completeTask:
            return NebliiColor.success
        case .moveTask, .reorderTasks, .mergeTasks:
            return NebliiColor.warmCream
        case .updateList, .updateTask, .addSubtasks, .reopenTask:
            return NebliiColor.primaryInk
        }
    }
}
