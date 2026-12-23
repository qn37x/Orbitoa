import SwiftUI

/// Lightweight suggested task template rendered in the To-Do inbox suggestions block.
public struct TodoSuggestedTask: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let emoji: String
    public let durationMinutes: Int
    public let badgeColor: NebliiBadgeColor
    public let priority: TaskPriority

    public init(
        id: String,
        title: String,
        emoji: String,
        durationMinutes: Int,
        badgeColor: NebliiBadgeColor,
        priority: TaskPriority
    ) {
        self.id = id
        self.title = title
        self.emoji = emoji
        self.durationMinutes = durationMinutes
        self.badgeColor = badgeColor
        self.priority = priority
    }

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
        HStack(spacing: NebliiSpacing.sm) {
            Button(action: onToggle) {
                HStack(spacing: 6) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(inkColor)
                            .accessibilityHidden(true)
                    }

                    Text(displayLabel)
                        .font(NebliiTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(inkColor)

                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(inkColor.opacity(0.85))
                        .rotationEffect(.degrees(isExpanded ? 0 : -180))
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, NebliiSpacing.sm)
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
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .frame(width: 30, height: 30)
                        .background(NebliiColor.oledElevated, in: Circle())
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
            HStack(spacing: NebliiSpacing.sm) {
                Text(placeholder)
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.tertiaryInk)

                Spacer()

                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .frame(width: 26, height: 26)
                    .background(NebliiColor.oledElevated, in: Circle())
            }
            .padding(.horizontal, NebliiSpacing.md)
            .frame(minHeight: 54)
            .background(
                NebliiColor.elevatedSurface.opacity(0.35),
                in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                    .strokeBorder(
                        NebliiColor.divider,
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
                HStack(spacing: NebliiSpacing.xs) {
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
                    .font(NebliiTypography.caption.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(NebliiColor.cosmicLatteInk)
            .padding(.horizontal, NebliiSpacing.sm)
            .frame(minHeight: 34)
            .background(NebliiColor.cosmicLatte, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear filter \(title)")
    }
}

/// Suggested tasks section with Outfit heading and Cosmic Latte `#FFF8E7` / `#111111` trailing `+` buttons.
struct TodoSuggestedTasksSection: View {
    let suggestions: [TodoSuggestedTask]
    let selectedListName: String?
    let showDuration: Bool
    let isLoading: Bool
    let onRefresh: () -> Void
    let onAddSuggestion: (TodoSuggestedTask) -> Void

    init(
        suggestions: [TodoSuggestedTask],
        selectedListName: String? = nil,
        showDuration: Bool = true,
        isLoading: Bool = false,
        onRefresh: @escaping () -> Void,
        onAddSuggestion: @escaping (TodoSuggestedTask) -> Void
    ) {
        self.suggestions = suggestions
        self.selectedListName = selectedListName
        self.showDuration = showDuration
        self.isLoading = isLoading
        self.onRefresh = onRefresh
        self.onAddSuggestion = onAddSuggestion
    }

    private var subtitleText: String {
        if let name = selectedListName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return "Based on \(name)"
        }
        return "Based on your list"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Suggested tasks")
                        .font(NebliiTypography.editorialHeadline)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text(subtitleText)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }

                Spacer()

                Button(action: onRefresh) {
                    Group {
                        if isLoading {
                            ProgressView()
                                .controlSize(.small)
                                .tint(NebliiColor.primaryInk)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(NebliiColor.primaryInk)
                        }
                    }
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
                .accessibilityLabel("Refresh suggested tasks")
            }

            if !suggestions.isEmpty {
                VStack(spacing: NebliiSpacing.xs) {
                    ForEach(suggestions) { item in
                        suggestionRow(item)
                    }
                }
            }
        }
        .padding(.top, NebliiSpacing.xs)
    }

    private func suggestionRow(_ item: TodoSuggestedTask) -> some View {
        HStack(spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                NebliiIconBadge(icon: item.emoji, color: item.badgeColor, size: 40)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                        .lineLimit(1)

                    if showDuration {
                        Text("\(item.durationMinutes)m")
                            .font(NebliiTypography.cardSubtitle)
                            .foregroundStyle(NebliiColor.secondaryInk)
                    }
                }

                Spacer(minLength: NebliiSpacing.xs)
            }
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, NebliiSpacing.sm)
            .nebliiCardStyle(cornerRadius: NebliiRadius.card)

            Button {
                onAddSuggestion(item)
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 32, height: 32)
                    .background(NebliiColor.cosmicLatte, in: Circle())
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
        VStack(spacing: NebliiSpacing.md) {
            NebliiOrbMascotView(mood: .idle, size: 56)

            Text(hasActiveFilters ? "No matching to-dos" : "Your To-Do inbox is clear")
                .font(NebliiTypography.editorialHeadline)
                .foregroundStyle(NebliiColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(
                hasActiveFilters
                    ? "Try clearing your filter to see more tasks."
                    : "Capture tasks here anytime and group them however you like."
            )
            .font(NebliiTypography.cardSubtitle)
            .foregroundStyle(NebliiColor.secondaryInk)
            .multilineTextAlignment(.center)

            if hasActiveFilters {
                NebliiSecondaryButton(
                    title: "Clear Filters",
                    leadingSystemImage: "xmark",
                    action: onClearFilters
                )
            } else {
                NebliiPrimaryButton(
                    title: "Add a To-Do",
                    trailingSystemImage: "plus",
                    action: onAddTask
                )
            }
        }
        .padding(NebliiSpacing.xl)
        .frame(maxWidth: .infinity)
        .nebliiCardStyle()
    }
}

struct TodoUndoDeletionBanner: View {
    let deletedTitle: String
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: NebliiSpacing.sm) {
            Text("Deleted \"\(deletedTitle)\"")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
                .lineLimit(1)

            Spacer(minLength: NebliiSpacing.xs)

            Button(action: onUndo) {
                Text("Undo")
                    .font(NebliiTypography.caption.weight(.bold))
                    .foregroundStyle(NebliiColor.warmCream)
                    .padding(.horizontal, NebliiSpacing.sm)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete \(deletedTitle)")

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss undo banner")
        }
        .padding(.leading, NebliiSpacing.md)
        .padding(.trailing, NebliiSpacing.xs)
        .nebliiGlassSurface(cornerRadius: NebliiRadius.pill)
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.bottom, NebliiSpacing.sm)
    }
}
