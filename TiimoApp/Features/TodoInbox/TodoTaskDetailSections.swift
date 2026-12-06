import SwiftUI

struct TodoTaskDetailHeaderCard: View {
    let task: TiimoTask
    let emoji: String
    let badgeColor: TiimoBadgeColor
    let titlePreview: String
    let priority: TaskPriority
    let durationMinutes: Int
    let onToggleComplete: () -> Void
    let onStartFocus: (() -> Void)?

    var body: some View {
        HStack(spacing: TiimoSpacing.md) {
            TiimoIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "✅",
                color: badgeColor,
                size: 48
            )

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text(titlePreview)
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .strikethrough(task.isCompleted)
                    .lineLimit(2)

                Text("\(max(1, durationMinutes)) min • \(priority.displayName) priority")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer(minLength: TiimoSpacing.xs)

            if let onStartFocus {
                Button(action: onStartFocus) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(TiimoColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .background(TiimoColor.lavenderSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start focus session")
            }

            Button(action: onToggleComplete) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? TiimoColor.success : TiimoColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "Mark incomplete" : "Mark complete")
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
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
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("Details")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            TextField("To-do title", text: $title)
                .font(TiimoTypography.cardSubtitle)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 48)
                .tiimoCardStyle(cornerRadius: TiimoRadius.md)
                .accessibilityLabel("To-do title")
                .onChange(of: title) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.destructive)
            }

            TextField("Notes or context", text: $notes, axis: .vertical)
                .font(TiimoTypography.cardSubtitle)
                .lineLimit(3...6)
                .padding(TiimoSpacing.md)
                .tiimoCardStyle(cornerRadius: TiimoRadius.md)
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
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Stepper(value: $durationMinutes, in: 1...480, step: 5) {
                HStack {
                    Text("Duration")
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.primaryInk)
                    Spacer()
                    Text("\(durationMinutes) min")
                        .font(TiimoTypography.cardTitle)
                        .foregroundStyle(TiimoColor.periwinkleAccent)
                }
            }
            .padding(.horizontal, TiimoSpacing.md)
            .frame(minHeight: 48)
            .tiimoCardStyle(cornerRadius: TiimoRadius.md)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(Self.durationPresets, id: \.self) { minutes in
                        let selected = durationMinutes == minutes
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text("\(minutes)m")
                                .font(selected ? TiimoTypography.caption.weight(.bold) : TiimoTypography.caption)
                                .foregroundStyle(selected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                                .padding(.horizontal, TiimoSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    selected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface,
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
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("List & Category")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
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

            HStack(spacing: TiimoSpacing.xs) {
                TextField("Category tag (optional)", text: $categoryText)
                    .font(TiimoTypography.cardSubtitle)
                    .padding(.horizontal, TiimoSpacing.md)
                    .frame(minHeight: 48)
                    .tiimoCardStyle(cornerRadius: TiimoRadius.md)
                    .accessibilityLabel("Category")

                if !categoryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        select { categoryText = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(TiimoColor.tertiaryInk)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear category")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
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
                        ? TiimoTypography.caption.weight(.bold)
                        : TiimoTypography.caption
                )
                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface,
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
            HStack(spacing: TiimoSpacing.xxs) {
                Text(emoji)
                Text(title)
                    .font(isSelected ? TiimoTypography.caption.weight(.bold) : TiimoTypography.caption)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
            .padding(.horizontal, TiimoSpacing.sm)
            .frame(minHeight: 44)
            .background(
                isSelected ? TiimoColor.periwinkleAccent : TiimoColor.elevatedSurface,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : TiimoColor.divider, lineWidth: 1)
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
    @Binding var badgeColor: TiimoBadgeColor
    let reduceMotion: Bool

    private static let emojiOptions = ["✅", "💳", "🧠", "🧺", "💻", "🌿", "📚", "☀️"]

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Badge")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(Self.emojiOptions, id: \.self) { symbol in
                        let selected = emoji == symbol
                        Button {
                            apply { emoji = symbol }
                        } label: {
                            Text(symbol)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .background(
                                    selected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                                    in: Circle()
                                )
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
                HStack(spacing: TiimoSpacing.xs) {
                    ForEach(TiimoBadgeColor.allCases) { swatch in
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
                                            selected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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

struct TodoTaskSubtasksSection: View {
    let task: TiimoTask
    @Binding var newSubtaskTitle: String
    let onAddSubtask: () -> Void
    let onToggleSubtask: (SubTask) -> Void
    let onDeleteSubtask: (SubTask) -> Void

    private var sortedSubtasks: [SubTask] {
        guard !task.isDeleted, task.modelContext != nil else {
            return []
        }
        return task.subtasks.sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            HStack {
                Text("Checklist")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Spacer()
                if !task.isDeleted, task.modelContext != nil, !task.subtasks.isEmpty {
                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
            }

            VStack(spacing: TiimoSpacing.xs) {
                ForEach(sortedSubtasks) { subtask in
                    subtaskRow(subtask)
                }

                HStack(spacing: TiimoSpacing.xs) {
                    TextField("Add a step...", text: $newSubtaskTitle)
                        .font(TiimoTypography.cardSubtitle)
                        .padding(.horizontal, TiimoSpacing.md)
                        .frame(minHeight: 44)
                        .tiimoCardStyle(cornerRadius: TiimoRadius.md)
                        .onSubmit(onAddSubtask)
                        .accessibilityLabel("New checklist step")

                    Button(action: onAddSubtask) {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(TiimoColor.invertedInk)
                            .frame(width: 44, height: 44)
                            .background(
                                TodoOrganizationEngine.normalizedNonEmpty(newSubtaskTitle) == nil
                                    ? TiimoColor.tertiaryInk
                                    : TiimoColor.periwinkleAccent,
                                in: Circle()
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(TodoOrganizationEngine.normalizedNonEmpty(newSubtaskTitle) == nil)
                    .accessibilityLabel("Add step")
                }
            }
        }
    }

    private func subtaskRow(_ subtask: SubTask) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Button {
                onToggleSubtask(subtask)
            } label: {
                HStack(spacing: TiimoSpacing.sm) {
                    Image(
                        systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle"
                    )
                    .font(.body.weight(.semibold))
                    .foregroundStyle(
                        subtask.isCompleted ? TiimoColor.success : TiimoColor.tertiaryInk
                    )

                    Text(subtask.title)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(
                            subtask.isCompleted ? TiimoColor.secondaryInk : TiimoColor.primaryInk
                        )
                        .strikethrough(subtask.isCompleted)
                        .multilineTextAlignment(.leading)

                    Spacer()
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(subtask.title)
            .accessibilityValue(subtask.isCompleted ? "Completed" : "Incomplete")

            Button(role: .destructive) {
                onDeleteSubtask(subtask)
            } label: {
                Image(systemName: "minus.circle")
                    .foregroundStyle(TiimoColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove step \(subtask.title)")
        }
        .padding(.horizontal, TiimoSpacing.sm)
        .tiimoCardStyle(cornerRadius: TiimoRadius.md)
    }
}
