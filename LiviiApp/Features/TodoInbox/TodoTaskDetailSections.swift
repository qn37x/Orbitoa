import SwiftUI

struct TodoTaskDetailHeaderCard: View {
    let task: LiviiTask
    let emoji: String
    let badgeColor: LiviiBadgeColor
    let titlePreview: String
    let priority: TaskPriority
    let durationMinutes: Int
    let onToggleComplete: () -> Void
    let onStartFocus: (() -> Void)?

    var body: some View {
        HStack(spacing: LiviiSpacing.md) {
            LiviiIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "✅",
                color: badgeColor,
                size: 48
            )

            VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
                Text(titlePreview)
                    .font(LiviiTypography.editorialHeadline)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .strikethrough(task.isCompleted)
                    .lineLimit(2)

                Text("\(max(1, durationMinutes)) min • \(priority.displayName) priority")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }

            Spacer(minLength: LiviiSpacing.xs)

            if let onStartFocus {
                Button(action: onStartFocus) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(LiviiColor.periwinkleAccent)
                        .frame(width: 44, height: 44)
                        .background(LiviiColor.lavenderSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start focus session")
            }

            Button(action: onToggleComplete) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(task.isCompleted ? LiviiColor.success : LiviiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(task.isCompleted ? "Mark incomplete" : "Mark complete")
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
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
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            Text("Details")
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)

            TextField("To-do title", text: $title)
                .font(LiviiTypography.cardSubtitle)
                .padding(.horizontal, LiviiSpacing.md)
                .frame(minHeight: 48)
                .liviiCardStyle(cornerRadius: LiviiRadius.md)
                .accessibilityLabel("To-do title")
                .onChange(of: title) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.destructive)
            }

            TextField("Notes or context", text: $notes, axis: .vertical)
                .font(LiviiTypography.cardSubtitle)
                .lineLimit(3...6)
                .padding(LiviiSpacing.md)
                .liviiCardStyle(cornerRadius: LiviiRadius.md)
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
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Stepper(value: $durationMinutes, in: 1...480, step: 5) {
                HStack {
                    Text("Duration")
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Spacer()
                    Text("\(durationMinutes) min")
                        .font(LiviiTypography.cardTitle)
                        .foregroundStyle(LiviiColor.periwinkleAccent)
                }
            }
            .padding(.horizontal, LiviiSpacing.md)
            .frame(minHeight: 48)
            .liviiCardStyle(cornerRadius: LiviiRadius.md)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LiviiSpacing.xs) {
                    ForEach(Self.durationPresets, id: \.self) { minutes in
                        let selected = durationMinutes == minutes
                        Button {
                            durationMinutes = minutes
                        } label: {
                            Text("\(minutes)m")
                                .font(selected ? LiviiTypography.caption.weight(.bold) : LiviiTypography.caption)
                                .foregroundStyle(selected ? LiviiColor.invertedInk : LiviiColor.primaryInk)
                                .padding(.horizontal, LiviiSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    selected ? LiviiColor.periwinkleAccent : LiviiColor.lavenderSurface,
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
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            Text("List & Category")
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LiviiSpacing.xs) {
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

            HStack(spacing: LiviiSpacing.xs) {
                TextField("Category tag (optional)", text: $categoryText)
                    .font(LiviiTypography.cardSubtitle)
                    .padding(.horizontal, LiviiSpacing.md)
                    .frame(minHeight: 48)
                    .liviiCardStyle(cornerRadius: LiviiRadius.md)
                    .accessibilityLabel("Category")

                if !categoryText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button {
                        select { categoryText = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(LiviiColor.tertiaryInk)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear category")
                }
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LiviiSpacing.xs) {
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
                        ? LiviiTypography.caption.weight(.bold)
                        : LiviiTypography.caption
                )
                .foregroundStyle(isSelected ? LiviiColor.invertedInk : LiviiColor.primaryInk)
                .padding(.horizontal, LiviiSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    isSelected ? LiviiColor.periwinkleAccent : LiviiColor.lavenderSurface,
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
            HStack(spacing: LiviiSpacing.xxs) {
                Text(emoji)
                Text(title)
                    .font(isSelected ? LiviiTypography.caption.weight(.bold) : LiviiTypography.caption)
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? LiviiColor.invertedInk : LiviiColor.primaryInk)
            .padding(.horizontal, LiviiSpacing.sm)
            .frame(minHeight: 44)
            .background(
                isSelected ? LiviiColor.periwinkleAccent : LiviiColor.elevatedSurface,
                in: Capsule()
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : LiviiColor.divider, lineWidth: 1)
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
    @Binding var badgeColor: LiviiBadgeColor
    let reduceMotion: Bool

    private static let emojiOptions = ["✅", "💳", "🧠", "🧺", "💻", "🌿", "📚", "☀️"]

    var body: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            Text("Badge")
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LiviiSpacing.xs) {
                    ForEach(Self.emojiOptions, id: \.self) { symbol in
                        let selected = emoji == symbol
                        Button {
                            apply { emoji = symbol }
                        } label: {
                            Text(symbol)
                                .font(.title3)
                                .frame(width: 44, height: 44)
                                .background(
                                    selected ? LiviiColor.lavenderSurface : LiviiColor.elevatedSurface,
                                    in: Circle()
                                )
                                .overlay(
                                    Circle()
                                        .strokeBorder(
                                            selected ? LiviiColor.periwinkleAccent : LiviiColor.divider,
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
                HStack(spacing: LiviiSpacing.xs) {
                    ForEach(LiviiBadgeColor.allCases) { swatch in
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
                                            selected ? LiviiColor.periwinkleAccent : LiviiColor.divider,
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
