import SwiftUI

struct TodoTaskDetailHeaderCard: View {
    let task: YolloaTask
    let emoji: String
    let badgeColor: YolloaBadgeColor
    let titlePreview: String
    let priority: TaskPriority
    let durationMinutes: Int
    let onToggleComplete: () -> Void
    let onStartFocus: (() -> Void)?

    var body: some View {
        HStack(spacing: YolloaSpacing.md) {
            YolloaIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "✅",
                color: badgeColor,
                size: 48
            )

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text(titlePreview)
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .strikethrough(task.isCompleted)
                    .lineLimit(2)

                Text("\(max(1, durationMinutes)) min • \(priority.displayName) priority")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: YolloaSpacing.xs)

            if let onStartFocus {
                Button(action: onStartFocus) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(YolloaColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .background(YolloaColor.lavenderSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start focus session")
            }

            Button(action: onToggleComplete) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? YolloaColor.success : YolloaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "Mark incomplete" : "Mark complete")
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("Details")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            TextField("To-do title", text: $title)
                .font(YolloaTypography.cardSubtitle)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 48)
                .yolloaCardStyle(cornerRadius: YolloaRadius.md)
                .accessibilityLabel("To-do title")
                .onChange(of: title) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.destructive)
            }

            TextField("Notes or context", text: $notes, axis: .vertical)
                .font(YolloaTypography.cardSubtitle)
                .lineLimit(3...6)
                .padding(YolloaSpacing.md)
                .yolloaCardStyle(cornerRadius: YolloaRadius.md)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Stepper(value: $durationMinutes, in: 1...480, step: 5) {
                HStack {
                    Text("Duration")
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.primaryInk)
                    Spacer()
                    Text("\(durationMinutes) min")
                        .font(YolloaTypography.cardTitle)
                        .foregroundStyle(YolloaColor.periwinkleAccent)
                }
            }
            .padding(.horizontal, YolloaSpacing.md)
            .frame(minHeight: 48)
            .yolloaCardStyle(cornerRadius: YolloaRadius.md)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(Self.durationPresets, id: \.self) { minutes in
                        let selected = durationMinutes == minutes
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text("\(minutes)m")
                                .font(selected ? YolloaTypography.caption.weight(.bold) : YolloaTypography.caption)
                                .foregroundStyle(selected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                                .padding(.horizontal, YolloaSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    selected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface,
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("List & Category")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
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

            HStack(spacing: YolloaSpacing.xs) {
                TextField("Category tag (optional)", text: $categoryText)
                    .font(YolloaTypography.cardSubtitle)
                    .padding(.horizontal, YolloaSpacing.md)
                    .frame(minHeight: 48)
                    .yolloaCardStyle(cornerRadius: YolloaRadius.md)
                    .accessibilityLabel("Category")

                if !categoryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        select { categoryText = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(YolloaColor.tertiaryInk)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear category")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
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
                        ? YolloaTypography.caption.weight(.bold)
                        : YolloaTypography.caption
                )
                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface,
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
            HStack(spacing: YolloaSpacing.xxs) {
                Text(emoji)
                Text(title)
                    .font(isSelected ? YolloaTypography.caption.weight(.bold) : YolloaTypography.caption)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
            .padding(.horizontal, YolloaSpacing.sm)
            .frame(minHeight: 44)
            .background(
                isSelected ? YolloaColor.periwinkleAccent : YolloaColor.elevatedSurface,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : YolloaColor.divider, lineWidth: 1)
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
    @Binding var badgeColor: YolloaBadgeColor
    let reduceMotion: Bool

    private static let emojiOptions = ["✅", "💳", "🧠", "🧺", "💻", "🌿", "📚", "☀️"]

    var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Badge")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(Self.emojiOptions, id: \.self) { symbol in
                        let selected = emoji == symbol
                        Button {
                            apply { emoji = symbol }
                        } label: {
                            Text(symbol)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .background(
                                    selected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                                    in: Circle()
                                )
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
                HStack(spacing: YolloaSpacing.xs) {
                    ForEach(YolloaBadgeColor.allCases) { swatch in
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
                                            selected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
    let task: YolloaTask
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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            HStack {
                Text("Checklist")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Spacer()
                if !task.isDeleted, task.modelContext != nil, !task.subtasks.isEmpty {
                    Text("\(task.completedSubtaskCount)/\(task.subtasks.count)")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
            }

            VStack(spacing: YolloaSpacing.xs) {
                ForEach(sortedSubtasks) { subtask in
                    subtaskRow(subtask)
                }

                HStack(spacing: YolloaSpacing.xs) {
                    TextField("Add a step...", text: $newSubtaskTitle)
                        .font(YolloaTypography.cardSubtitle)
                        .padding(.horizontal, YolloaSpacing.md)
                        .frame(minHeight: 44)
                        .yolloaCardStyle(cornerRadius: YolloaRadius.md)
                        .onSubmit(onAddSubtask)
                        .accessibilityLabel("New checklist step")

                    Button(action: onAddSubtask) {
                        Image(systemName: "plus")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(YolloaColor.invertedInk)
                            .frame(width: 44, height: 44)
                            .background(
                                TodoOrganizationEngine.normalizedNonEmpty(newSubtaskTitle) == nil
                                    ? YolloaColor.tertiaryInk
                                    : YolloaColor.periwinkleAccent,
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
        HStack(spacing: YolloaSpacing.xs) {
            Button {
                onToggleSubtask(subtask)
            } label: {
                HStack(spacing: YolloaSpacing.sm) {
                    Image(
                        systemName: subtask.isCompleted ? "checkmark.circle.fill" : "circle"
                    )
                    .font(.body.weight(.semibold))
                    .foregroundStyle(
                        subtask.isCompleted ? YolloaColor.success : YolloaColor.tertiaryInk
                    )

                    Text(subtask.title)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(
                            subtask.isCompleted ? YolloaColor.secondaryInk : YolloaColor.primaryInk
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
                    .foregroundStyle(YolloaColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove step \(subtask.title)")
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .yolloaCardStyle(cornerRadius: YolloaRadius.md)
    }
}
