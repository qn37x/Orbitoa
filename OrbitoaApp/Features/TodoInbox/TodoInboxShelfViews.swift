import SwiftUI

/// Lightweight suggested task template rendered in the To-Do inbox suggestions block.
struct TodoSuggestedTask: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let emoji: String
    let durationMinutes: Int
    let badgeColor: OrbitoaBadgeColor
    let priority: TaskPriority

    static let catalog: [TodoSuggestedTask] = [
        TodoSuggestedTask(
            id: "clean-kitchen-counters",
            title: "Clean kitchen counters",
            emoji: "🧽",
            durationMinutes: 15,
            badgeColor: .sky,
            priority: .medium
        ),
        TodoSuggestedTask(
            id: "review-todo-list",
            title: "Review to-do list",
            emoji: "📋",
            durationMinutes: 15,
            badgeColor: .cream,
            priority: .medium
        ),
        TodoSuggestedTask(
            id: "wash-dishes",
            title: "Wash dishes",
            emoji: "🧼",
            durationMinutes: 15,
            badgeColor: .mint,
            priority: .low
        ),
        TodoSuggestedTask(
            id: "take-medication",
            title: "Take medication",
            emoji: "💊",
            durationMinutes: 15,
            badgeColor: .butter,
            priority: .high
        ),
        TodoSuggestedTask(
            id: "take-out-trash",
            title: "Take out the trash",
            emoji: "🗑️",
            durationMinutes: 15,
            badgeColor: .cream,
            priority: .low
        ),
        TodoSuggestedTask(
            id: "fill-water",
            title: "Fill the water bottle",
            emoji: "💧",
            durationMinutes: 15,
            badgeColor: .sky,
            priority: .low
        ),
        TodoSuggestedTask(
            id: "desk-surface",
            title: "Organize the desk surface",
            emoji: "🖥️",
            durationMinutes: 15,
            badgeColor: .sky,
            priority: .low
        )
    ]
}

/// Collapsible section header pill (`TO-DO (3)`, `DONE (2)`, `HIGH`, etc.) with optional trailing `+` action.
struct TodoPrioritySectionHeader: View {
    let title: String
    let count: Int?
    let systemImage: String?
    let surfaceColor: Color
    let inkColor: Color
    let isExpanded: Bool
    let onToggle: () -> Void
    let onAdd: (() -> Void)?

    var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Button(action: onToggle) {
                HStack(spacing: 6) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(inkColor)
                            .accessibilityHidden(true)
                    }

                    Text(displayLabel)
                        .font(OrbitoaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(inkColor)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(inkColor.opacity(0.85))
                        .rotationEffect(.degrees(isExpanded ? 0 : -180))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, OrbitoaSpacing.sm)
                .padding(.vertical, 7)
                .frame(minHeight: 34)
                .background(surfaceColor, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(displayLabel)
            .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")

            Spacer()

            if let onAdd {
                Button(action: onAdd) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .frame(width: 30, height: 30)
                        .background(OrbitoaColor.oledElevated, in: Circle())
                }
                .buttonStyle(.plain)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Add task to \(title)")
            }
        }
    }

    private var displayLabel: String {
        if let count, count > 0 {
            return "\(title.uppercased()) (\(count))"
        }
        return title.uppercased()
    }
}

/// Dashed-border OLED empty placeholder row with trailing `+` button for quick task capture.
struct TodoDashedPlaceholderRow: View {
    let placeholder: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Text(placeholder)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.tertiaryInk)

                Spacer()

                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(width: 26, height: 26)
                    .background(OrbitoaColor.oledElevated, in: Circle())
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .frame(minHeight: 54)
            .background(
                OrbitoaColor.elevatedSurface.opacity(0.35),
                in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                    .strokeBorder(
                        OrbitoaColor.divider,
                        style: StrokeStyle(lineWidth: 1.25, dash: [6, 5])
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(placeholder)
        .accessibilityHint("Double tap to add a task")
    }
}

/// Compact active-filter pill strip shown only when a category filter is applied.
struct TodoActiveFiltersBar: View {
    let selectedListName: String?
    let selectedCategory: String?
    let onClearList: () -> Void
    let onClearCategory: () -> Void

    var body: some View {
        if selectedCategory != nil {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    if let selectedCategory {
                        filterPill(icon: "tag", title: selectedCategory, onClear: onClearCategory)
                    }
                }
            }
        }
    }

    private func filterPill(icon: String, title: String, onClear: @escaping () -> Void) -> some View {
        Button(action: onClear) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
                Text(title)
                    .font(OrbitoaTypography.caption.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(OrbitoaColor.cosmicLatteInk)
            .padding(.horizontal, OrbitoaSpacing.sm)
            .frame(minHeight: 34)
            .background(OrbitoaColor.cosmicLatte, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear filter \(title)")
    }
}

/// Suggested tasks section with Outfit heading and Cosmic Latte `#FFF8E7` / `#111111` trailing `+` buttons.
struct TodoSuggestedTasksSection: View {
    let suggestions: [TodoSuggestedTask]
    let showDuration: Bool
    let onRefresh: () -> Void
    let onAddSuggestion: (TodoSuggestedTask) -> Void

    init(
        suggestions: [TodoSuggestedTask],
        showDuration: Bool = true,
        onRefresh: @escaping () -> Void,
        onAddSuggestion: @escaping (TodoSuggestedTask) -> Void
    ) {
        self.suggestions = suggestions
        self.showDuration = showDuration
        self.onRefresh = onRefresh
        self.onAddSuggestion = onAddSuggestion
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Suggested tasks")
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("Based on your list")
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer()

                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh suggested tasks")
            }

            VStack(spacing: OrbitoaSpacing.xs) {
                ForEach(suggestions) { item in
                    suggestionRow(item)
                }
            }
        }
        .padding(.top, OrbitoaSpacing.xs)
    }

    private func suggestionRow(_ item: TodoSuggestedTask) -> some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaIconBadge(icon: item.emoji, color: item.badgeColor, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .lineLimit(1)

                    if showDuration {
                        Text("\(item.durationMinutes)m")
                            .font(OrbitoaTypography.cardSubtitle)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                    }
                }

                Spacer(minLength: OrbitoaSpacing.xs)
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, OrbitoaSpacing.sm)
            .orbitoaCardStyle(cornerRadius: OrbitoaRadius.card)

            Button {
                onAddSuggestion(item)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                    .frame(width: 32, height: 32)
                    .background(OrbitoaColor.cosmicLatte, in: Circle())
            }
            .buttonStyle(.plain)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .accessibilityLabel("Add suggested task \(item.title)")
        }
    }
}

struct TodoEmptyInboxCard: View {
    let hasActiveFilters: Bool
    let onClearFilters: () -> Void
    let onAddTask: () -> Void

    var body: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            OrbitoaOrbMascotView(mood: .idle, size: 56)

            Text(hasActiveFilters ? "No matching to-dos" : "Your To-Do inbox is clear")
                .font(OrbitoaTypography.editorialHeadline)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(
                hasActiveFilters
                    ? "Try clearing your filter to see more tasks."
                    : "Capture tasks here anytime and group them however you like."
            )
            .font(OrbitoaTypography.cardSubtitle)
            .foregroundStyle(OrbitoaColor.secondaryInk)
            .multilineTextAlignment(.center)

            if hasActiveFilters {
                OrbitoaSecondaryButton(
                    title: "Clear Filters",
                    leadingSystemImage: "xmark",
                    action: onClearFilters
                )
            } else {
                OrbitoaPrimaryButton(
                    title: "Add a To-Do",
                    trailingSystemImage: "plus",
                    action: onAddTask
                )
            }
        }
        .padding(OrbitoaSpacing.xl)
        .frame(maxWidth: .infinity)
        .orbitoaCardStyle()
    }
}

struct TodoUndoDeletionBanner: View {
    let deletedTitle: String
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            Text("Deleted \"\(deletedTitle)\"")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(1)

            Spacer(minLength: OrbitoaSpacing.xs)

            Button(action: onUndo) {
                Text("Undo")
                    .font(OrbitoaTypography.caption.weight(.bold))
                    .foregroundStyle(OrbitoaColor.cosmicLatte)
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete \(deletedTitle)")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(OrbitoaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss undo banner")
        }
        .padding(.leading, OrbitoaSpacing.md)
        .padding(.trailing, OrbitoaSpacing.xs)
        .orbitoaGlassSurface(cornerRadius: OrbitoaRadius.pill)
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.bottom, OrbitoaSpacing.sm)
    }
}
