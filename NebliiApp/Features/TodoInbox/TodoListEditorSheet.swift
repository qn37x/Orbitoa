import SwiftData
import SwiftUI

/// Modal sheet for creating, editing, pinning, or deleting a `TaskList`.
public struct TodoListEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let viewModel: TodoInboxViewModel
    private let editingList: TaskList?
    private let availableCategories: [String]
    private let onSaved: (TaskList?) -> Void
    private let onDeleted: () -> Void

    @State private var name: String
    @State private var details: String
    @State private var emoji: String
    @State private var badgeColor: NebliiBadgeColor
    @State private var category: String
    @State private var isPinned: Bool
    @State private var showDeleteConfirmation = false
    @State private var validationError: String?

    private static let emojiPresets = [
        "📋", "🏡", "💻", "🧺", "🛒", "🧠",
        "🌿", "🎨", "📚", "✈️", "💪", "🎵"
    ]

    private static let defaultCategorySuggestions = [
        "General", "Life", "Work", "Home", "Focus", "Wellness"
    ]

    public init(
        viewModel: TodoInboxViewModel,
        editingList: TaskList? = nil,
        availableCategories: [String] = [],
        onSaved: @escaping (TaskList?) -> Void = { _ in },
        onDeleted: @escaping () -> Void = {}
    ) {
        self.viewModel = viewModel
        self.editingList = editingList
        self.availableCategories = availableCategories
        self.onSaved = onSaved
        self.onDeleted = onDeleted
        _name = State(initialValue: editingList?.name ?? "")
        _details = State(initialValue: editingList?.details ?? "")
        _emoji = State(initialValue: editingList?.emoji ?? "📋")
        _badgeColor = State(initialValue: editingList?.badgeColor ?? .cream)
        _category = State(initialValue: editingList?.category ?? "General")
        _isPinned = State(initialValue: editingList?.isPinned ?? false)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                    previewCard
                    nameSection
                    detailsSection
                    emojiSection
                    colorSwatchesSection
                    categorySection
                    pinSection
                    saveButton
                    if editingList != nil {
                        deleteListButton
                    }
                }
                .padding(NebliiSpacing.md)
            }
            .background(NebliiColor.canvas.ignoresSafeArea())
            .navigationTitle(editingList == nil ? "New List" : "Edit List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            .confirmationDialog(
                "Delete \"\(TodoOrganizationEngine.validateListName(name) ?? "List")\"?",
                isPresented: $showDeleteConfirmation,
                titleVisibility: .visible
            ) {
                Button("Delete List", role: .destructive) {
                    confirmDeleteList()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Tasks in this list will stay in your To-Do inbox without a list.")
            }
        }
    }
}

private extension TodoListEditorSheet {
    var canSave: Bool {
        TodoOrganizationEngine.validateListName(name) != nil
    }

    var mergedCategorySuggestions: [String] {
        var seen: Set<String> = []
        var result: [String] = []
        for item in availableCategories + Self.defaultCategorySuggestions {
            guard let trimmed = TodoOrganizationEngine.normalizedNonEmpty(item) else {
                continue
            }
            if seen.insert(trimmed.lowercased()).inserted {
                result.append(trimmed)
            }
        }
        return result
    }

    var previewCard: some View {
        HStack(spacing: NebliiSpacing.md) {
            NebliiIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "📋",
                color: badgeColor,
                size: 52
            )

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text(TodoOrganizationEngine.validateListName(name) ?? "Untitled list")
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(1)

                HStack(spacing: NebliiSpacing.xs) {
                    Text(TodoOrganizationEngine.normalizedNonEmpty(category) ?? "General")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)

                    if isPinned {
                        Label("Pinned", systemImage: "pin.fill")
                            .font(NebliiTypography.caption)
                            .foregroundStyle(NebliiColor.cosmicLatte)
                    }
                }
            }

            Spacer()
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("List preview")
    }

    var nameSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("List Name")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            TextField("e.g. Cleaning, Creative Projects", text: $name)
                .font(NebliiTypography.cardSubtitle)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 48)
                .nebliiCardStyle(cornerRadius: NebliiRadius.md)
                .accessibilityLabel("List name")
                .onChange(of: name) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.destructive)
            }
        }
    }

    var detailsSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Description")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            TextField(
                "Describe what belongs in this list (optional)",
                text: $details,
                axis: .vertical
            )
            .font(NebliiTypography.cardSubtitle)
            .lineLimit(2...5)
            .padding(.horizontal, NebliiSpacing.md)
            .padding(.vertical, NebliiSpacing.sm)
            .nebliiCardStyle(cornerRadius: NebliiRadius.md)
            .accessibilityLabel("List description")
        }
    }

    var emojiSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            HStack {
                Text("Emoji")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                TextField("Custom", text: $emoji)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, NebliiSpacing.xs)
                    .frame(minWidth: 56, minHeight: 44)
                    .nebliiCardStyle(cornerRadius: NebliiRadius.sm)
                    .accessibilityLabel("Custom emoji")
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: NebliiSpacing.xs), count: 6),
                spacing: NebliiSpacing.xs
            ) {
                ForEach(Self.emojiPresets, id: \.self) { item in
                    emojiButton(for: item)
                }
            }
        }
    }

    func emojiButton(for item: String) -> some View {
        let isSelected = emoji == item
        return Button {
            selectWithOptionalMotion {
                emoji = item
            }
        } label: {
            Text(item)
                .font(.title3)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    isSelected ? NebliiColor.oledElevated : NebliiColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                        .strokeBorder(
                            isSelected ? NebliiColor.cosmicLatte : NebliiColor.divider,
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Emoji \(item)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    var colorSwatchesSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Badge Color")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: NebliiSpacing.xs), count: 4),
                spacing: NebliiSpacing.xs
            ) {
                ForEach(NebliiBadgeColor.allCases) { swatch in
                    colorSwatchButton(for: swatch)
                }
            }
        }
    }

    func colorSwatchButton(for swatch: NebliiBadgeColor) -> some View {
        let isSelected = badgeColor == swatch
        return Button {
            selectWithOptionalMotion {
                badgeColor = swatch
            }
        } label: {
            HStack(spacing: NebliiSpacing.xxs) {
                Circle()
                    .fill(swatch.fillColor)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Circle().strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                Text(swatch.displayName)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, NebliiSpacing.xs)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                isSelected ? NebliiColor.oledElevated : NebliiColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                    .strokeBorder(
                        isSelected ? NebliiColor.cosmicLatte : NebliiColor.divider,
                        lineWidth: isSelected ? 2 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(swatch.displayName) color")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

private extension TodoListEditorSheet {
    var categorySection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            Text("Category Tag")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            TextField("Category (e.g. Life, Work)", text: $category)
                .font(NebliiTypography.cardSubtitle)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 48)
                .nebliiCardStyle(cornerRadius: NebliiRadius.md)
                .accessibilityLabel("Category tag")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: NebliiSpacing.xs) {
                    ForEach(mergedCategorySuggestions, id: \.self) { suggestion in
                        let isSelected = category.trimmingCharacters(in: .whitespacesAndNewlines)
                            .localizedCaseInsensitiveCompare(suggestion) == .orderedSame
                        Button {
                            selectWithOptionalMotion {
                                category = suggestion
                            }
                        } label: {
                            Text(suggestion)
                                .font(
                                    isSelected
                                        ? NebliiTypography.caption.weight(.bold)
                                        : NebliiTypography.caption
                                )
                                .foregroundStyle(
                                    isSelected ? NebliiColor.cosmicLatteInk : NebliiColor.primaryInk
                                )
                                .padding(.horizontal, NebliiSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    isSelected ? NebliiColor.cosmicLatte : NebliiColor.oledElevated,
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Category \(suggestion)")
                        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                    }
                }
            }
        }
    }

    var pinSection: some View {
        Toggle(isOn: $isPinned) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Pin list")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Text("Pinned lists appear first in your To-Do shelf.")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
        .tint(NebliiColor.cosmicLatte)
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    var saveButton: some View {
        NebliiPrimaryButton(
            title: editingList == nil ? "Create List" : "Save Changes",
            trailingSystemImage: "checkmark",
            isEnabled: canSave
        ) {
            saveList()
        }
    }

    var deleteListButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Delete List", systemImage: "trash")
                .font(NebliiTypography.ctaLabel)
                .foregroundStyle(NebliiColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    NebliiColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(NebliiColor.destructive.opacity(0.35), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete list")
        .accessibilityHint("Deletes this list and keeps its tasks in your inbox")
    }
}

private extension TodoListEditorSheet {
    func selectWithOptionalMotion(_ action: () -> Void) {
        if reduceMotion {
            action()
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                action()
            }
        }
    }

    func saveList() {
        if let editingList {
            let draft = TodoListDraft(
                name: name, details: details, emoji: emoji,
                color: badgeColor, category: category, isPinned: isPinned
            )
            guard viewModel.updateList(editingList, with: draft, in: modelContext) else {
                validationError = "Please enter a non-empty list name."
                return
            }
            onSaved(editingList)
            dismiss()
        } else {
            guard let created = viewModel.createList(
                name: name, details: details, emoji: emoji, color: badgeColor,
                category: category, isPinned: isPinned, in: modelContext
            ) else {
                validationError = "Please enter a non-empty list name."
                return
            }
            onSaved(created)
            dismiss()
        }
    }

    func confirmDeleteList() {
        guard let editingList else { return }
        viewModel.deleteList(editingList, in: modelContext)
        onDeleted()
        dismiss()
    }
}
