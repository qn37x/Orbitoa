import SwiftUI

/// Grok-Bot-styled "Needs your OK" interactive approval card for a `LiviiProposedWorkspacePlan`.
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

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            if !plan.isApplied {
                approvalEyebrow
            }
            headerRow
            operationsList
            footerRow
        }
        .padding(LiviiSpacing.md)
        .background(shape.fill(LiviiColor.elevatedSurface))
        .overlay(
            shape.strokeBorder(
                hasDestructiveSelection && !plan.isApplied
                    ? LiviiColor.destructive.opacity(0.45)
                    : LiviiColor.hairlineBorder,
                lineWidth: 1
            )
        )
    }

    private var approvalEyebrow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(hasDestructiveSelection ? LiviiColor.destructive : LiviiColor.warmCream)
                .frame(width: 6, height: 6)

            Text("Needs your OK")
                .font(LiviiTypography.microLabel)
                .foregroundStyle(LiviiColor.secondaryInk)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(LiviiColor.oledElevated, in: Capsule())
        .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: LiviiSpacing.sm) {
            LiviiIconBadge(
                icon: plan.isApplied ? "checkmark.circle.fill" : "slider.horizontal.3",
                isSystemImage: true,
                color: plan.isApplied ? .mint : .cream,
                size: 38
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(plan.planTitle)
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .lineLimit(2)

                Text(plan.summaryLine)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }

            Spacer(minLength: 0)

            if !plan.isApplied {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(LiviiColor.secondaryInk)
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
        let listContent = VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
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

    private func operationRow(_ item: LiviiWorkspaceChangeItem) -> some View {
        let tint = badgeTint(for: item.kind)
        return Button {
            guard !plan.isApplied else { return }
            onToggleOperation(item.id)
        } label: {
            HStack(alignment: .top, spacing: LiviiSpacing.xs) {
                Image(systemName: item.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(
                        item.isSelected
                            ? (item.kind.isDestructive ? LiviiColor.destructive : LiviiColor.warmCream)
                            : LiviiColor.secondaryInk.opacity(0.6)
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
                            .background(Capsule().fill(tint.opacity(0.14)))

                        Text(item.displayTitle)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(
                                item.isSelected ? LiviiColor.primaryInk : LiviiColor.secondaryInk
                            )
                            .lineLimit(2)
                    }

                    if let diff = item.diffSubtitle {
                        Text(diff)
                            .font(LiviiTypography.caption)
                            .foregroundStyle(
                                item.kind.isDestructive ? LiviiColor.destructive.opacity(0.9) : LiviiColor.secondaryInk
                            )
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, LiviiSpacing.sm)
            .padding(.vertical, LiviiSpacing.xs)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        item.kind.isDestructive && item.isSelected
                            ? LiviiColor.destructive.opacity(0.08)
                            : LiviiColor.oledElevated
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
            )
            .opacity(item.isSelected ? 1.0 : 0.56)
        }
        .buttonStyle(.plain)
        .disabled(plan.isApplied)
        .accessibilityLabel("\(item.kind.badgeLabel): \(item.displayTitle)")
        .accessibilityValue(item.isSelected ? "Selected" : "Not selected")
    }

    @ViewBuilder
    private var footerRow: some View {
        if plan.isApplied {
            HStack(spacing: LiviiSpacing.xs) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(.subheadline, weight: .semibold))
                    Text("Changes applied")
                        .font(LiviiTypography.ctaLabel)
                }
                .foregroundStyle(LiviiColor.success)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(Capsule().fill(LiviiColor.success.opacity(0.16)))

                if canUndo, let onUndo {
                    Button(action: onUndo) {
                        HStack(spacing: 5) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(.subheadline, weight: .semibold))
                            Text("Undo")
                                .font(LiviiTypography.ctaLabel)
                        }
                        .foregroundStyle(LiviiColor.primaryInk)
                        .padding(.horizontal, LiviiSpacing.md)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(LiviiColor.oledElevated))
                        .overlay(Capsule().strokeBorder(LiviiColor.controlBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Undo applied changes")
                }
            }
        } else {
            Button(action: onApply) {
                HStack(spacing: LiviiSpacing.xs) {
                    Image(systemName: hasDestructiveSelection ? "exclamationmark.triangle.fill" : "checkmark")
                        .font(.system(.subheadline, weight: .semibold))
                        .accessibilityHidden(true)

                    Text("Apply changes (\(selectedCount))")
                        .font(LiviiTypography.ctaLabel)
                }
                .foregroundStyle(
                    hasDestructiveSelection ? Color.white : LiviiColor.cosmicLatteInk
                )
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(
                    Capsule().fill(
                        hasDestructiveSelection ? LiviiColor.destructive : LiviiColor.cosmicLatte
                    )
                )
                .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(selectedCount == 0)
            .opacity(selectedCount == 0 ? 0.45 : 1.0)
            .accessibilityLabel("Apply \(selectedCount) selected workspace changes")
        }
    }

    private func badgeTint(for kind: LiviiWorkspaceOperationKind) -> Color {
        switch kind {
        case .deleteTask, .deleteList:
            return LiviiColor.destructive
        case .createList, .createTask, .convertToRoutine:
            return LiviiColor.warmCream
        case .completeTask:
            return LiviiColor.success
        case .moveTask, .reorderTasks, .mergeTasks:
            return LiviiColor.primaryInk
        case .updateList, .updateTask, .addSubtasks, .reopenTask:
            return LiviiColor.secondaryInk
        }
    }
}
