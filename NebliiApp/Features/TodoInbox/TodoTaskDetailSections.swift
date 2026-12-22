import SwiftUI

struct TodoTaskDetailHeaderCard: View {
    let task: NebliiTask
    let emoji: String
    let badgeColor: NebliiBadgeColor
    let titlePreview: String
    let priority: TaskPriority
    let durationMinutes: Int
    let onToggleComplete: () -> Void
    let onStartFocus: (() -> Void)?

    var body: some View {
        HStack(spacing: NebliiSpacing.md) {
            NebliiIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "✅",
                color: badgeColor,
                size: 48
            )

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text(titlePreview)
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .strikethrough(task.isCompleted)
                    .lineLimit(2)

                Text("\(max(1, durationMinutes)) min • \(priority.displayName) priority")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

            if let onStartFocus {
                Button(action: onStartFocus) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(NebliiColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .background(NebliiColor.lavenderSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start focus session")
            }

            Button(action: onToggleComplete) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? NebliiColor.success : NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "Mark incomplete" : "Mark complete")
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }
}

struct TodoTaskCoreFieldsSection: View {
    @Binding var title: String
    @Binding var notes: String
    @Binding var priority: TaskPriority
    @Binding var durationMinutes: Int
    @Binding var validationError: String?

    private static let durationPresets = [10, 15, 30, 45, 60, 90]

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("Details")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            TextField("To-do title", text: $title)
                .font(NebliiTypography.cardSubtitle)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 48)
                .nebliiCardStyle(cornerRadius: NebliiRadius.md)
                .accessibilityLabel("To-do title")
                .onChange(of: title) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.destructive)
            }

            TextField("Notes or context", text: $notes, axis: .vertical)
                .font(NebliiTypography.cardSubtitle)
                .lineLimit(3...6)
                .padding(NebliiSpacing.md)
                .nebliiCardStyle(cornerRadius: NebliiRadius.md)
                .accessibilityLabel("Notes")

            Picker("Priority", selection: $priority) {
                ForEach(TaskPriority.allCases) { level in
                    Text(level.displayName).tag(level)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Priority")

            durationSelector
        }
    }

    private var durationSelector: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Stepper(value: $durationMinutes, in: 1...480, step: 5) {
                HStack {
                    Text("Duration")
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.primaryInk)
                    Spacer()
                    Text("\(durationMinutes) min")
                        .font(NebliiTypography.cardTitle)
                        .foregroundStyle(NebliiColor.periwinkleAccent)
                }
            }
            .padding(.horizontal, NebliiSpacing.md)
            .frame(minHeight: 48)
            .nebliiCardStyle(cornerRadius: NebliiRadius.md)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(Self.durationPresets, id: \.self) { minutes in
                        let selected = durationMinutes == minutes
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text("\(minutes)m")
                                .font(selected ? NebliiTypography.caption.weight(.bold) : NebliiTypography.caption)
                                .foregroundStyle(selected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                                .padding(.horizontal, NebliiSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    selected ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(minutes) minutes")
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                    }
                }
            }
        }
    }
}

struct TodoTaskOrganizationSection: View {
    let lists: [TaskList]
    @Binding var selectedListID: UUID?
    @Binding var categoryText: String
    let suggestedCategories: [String]
    let reduceMotion: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("List & Category")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    listPill(title: "Inbox", emoji: "📥", isSelected: selectedListID == nil) {
                        select { selectedListID = nil }
                    }
                    ForEach(lists) { list in
                        listPill(title: list.name, emoji: list.emoji, isSelected: selectedListID == list.id) {
                            select { selectedListID = list.id }
                        }
                    }
                }
            }

            HStack(spacing: NebliiSpacing.xs) {
                TextField("Category tag (optional)", text: $categoryText)
                    .font(NebliiTypography.cardSubtitle)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 48)
                    .nebliiCardStyle(cornerRadius: NebliiRadius.md)
                    .accessibilityLabel("Category")

                if !categoryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        select { categoryText = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(NebliiColor.tertiaryInk)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear category")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(suggestedCategories, id: \.self) { category in
                        categoryChip(for: category)
                    }
                }
            }
        }
    }

    private func categoryChip(for category: String) -> some View {
        let isSelected = categoryText.trimmingCharacters(in: .whitespacesAndNewlines)
            .localizedCaseInsensitiveCompare(category) == .orderedSame
        return Button {
            select { categoryText = category }
        } label: {
            Text(category)
                .font(
                    isSelected
                        ? NebliiTypography.caption.weight(.bold)
                        : NebliiTypography.caption
                )
                .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? NebliiColor.periwinkleAccent : NebliiColor.lavenderSurface,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Category \(category)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func listPill(
        title: String,
        emoji: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: NebliiSpacing.xxs) {
                Text(emoji)
                Text(title)
                    .font(isSelected ? NebliiTypography.caption.weight(.bold) : NebliiTypography.caption)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
            .padding(.horizontal, NebliiSpacing.sm)
            .frame(minHeight: 44)
            .background(
                isSelected ? NebliiColor.periwinkleAccent : NebliiColor.elevatedSurface,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : NebliiColor.divider, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Move to \(title)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func select(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                action()
            }
        }
    }
}

struct TodoTaskAppearanceSection: View {
    @Binding var emoji: String
    @Binding var badgeColor: NebliiBadgeColor
    let reduceMotion: Bool

    private static let emojiOptions = ["✅", "💳", "🧠", "🧺", "💻", "🌿", "📚", "☀️"]

    var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Badge")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(Self.emojiOptions, id: \.self) { symbol in
                        let selected = emoji == symbol
                        Button {
                            apply { emoji = symbol }
                        } label: {
                            Text(symbol)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .background(
                                    selected ? NebliiColor.lavenderSurface : NebliiColor.elevatedSurface,
                                    in: Circle()
                                )
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
                                            lineWidth: selected ? 2 : 1
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Emoji \(symbol)")
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                    }
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(NebliiBadgeColor.allCases) { swatch in
                        let selected = badgeColor == swatch
                        Button {
                            apply { badgeColor = swatch }
                        } label: {
                            Circle()
                                .fill(swatch.fillColor)
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
                                            lineWidth: selected ? 2.5 : 1
                                        )
                                )
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(swatch.displayName) badge color")
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                    }
                }
            }
        }
    }

    private func apply(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                action()
            }
        }
    }
}
