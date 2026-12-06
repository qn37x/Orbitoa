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
    @State private var emoji: String
    @State private var badgeColor: TiimoBadgeColor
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
        _emoji = State(initialValue: editingList?.emoji ?? "📋")
        _badgeColor = State(initialValue: editingList?.badgeColor ?? .lavender)
        _category = State(initialValue: editingList?.category ?? "General")
        _isPinned = State(initialValue: editingList?.isPinned ?? false)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    previewCard
                    nameSection
                    emojiSection
                    colorSwatchesSection
                    categorySection
                    pinSection
                    saveButton
                    if editingList != nil {
                        deleteListButton
                    }
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas.ignoresSafeArea())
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
        HStack(spacing: TiimoSpacing.md) {
            TiimoIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "📋",
                color: badgeColor,
                size: 52
            )

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text(TodoOrganizationEngine.validateListName(name) ?? "Untitled list")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(1)

                HStack(spacing: TiimoSpacing.xs) {
                    Text(TodoOrganizationEngine.normalizedNonEmpty(category) ?? "General")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)

                    if isPinned {
                        Label("Pinned", systemImage: "pin.fill")
                            .font(TiimoTypography.caption)
                            .foregroundStyle(TiimoColor.periwinkleAccent)
                    }
                }
            }

            Spacer()
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("List preview")
    }

    var nameSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("List Name")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            TextField("e.g. Errands, Creative Projects", text: $name)
                .font(TiimoTypography.cardSubtitle)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 48)
                .tiimoCardStyle(cornerRadius: TiimoRadius.md)
                .accessibilityLabel("List name")
                .onChange(of: name) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.destructive)
            }
        }
    }

    var emojiSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            HStack {
                Text("Emoji")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Spacer()
                TextField("Custom", text: $emoji)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, TiimoSpacing.xs)
                    .frame(minWidth: 56, minHeight: 44)
                    .tiimoCardStyle(cornerRadius: TiimoRadius.sm)
                    .accessibilityLabel("Custom emoji")
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: TiimoSpacing.xs), count: 6),
                spacing: TiimoSpacing.xs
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
                    isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                        .strokeBorder(
                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Emoji \(item)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    var colorSwatchesSection: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Badge Color")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: TiimoSpacing.xs), count: 4),
                spacing: TiimoSpacing.xs
            ) {
                ForEach(TiimoBadgeColor.allCases) { swatch in
                    colorSwatchButton(for: swatch)
                }
            }
        }
    }

    func colorSwatchButton(for swatch: TiimoBadgeColor) -> some View {
        let isSelected = badgeColor == swatch
        return Button {
            selectWithOptionalMotion {
                badgeColor = swatch
            }
        } label: {
            HStack(spacing: TiimoSpacing.xxs) {
                Circle()
                    .fill(swatch.fillColor)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Circle().strokeBorder(TiimoColor.divider, lineWidth: 1)
                    )
                Text(swatch.displayName)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, TiimoSpacing.xs)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                isSelected ? TiimoColor.lavenderSurface : TiimoColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                    .strokeBorder(
                        isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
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
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            Text("Category Tag")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            TextField("Category (e.g. Life, Work)", text: $category)
                .font(TiimoTypography.cardSubtitle)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 48)
                .tiimoCardStyle(cornerRadius: TiimoRadius.md)
                .accessibilityLabel("Category tag")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: TiimoSpacing.xs) {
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
                                        ? TiimoTypography.caption.weight(.bold)
                                        : TiimoTypography.caption
                                )
                                .foregroundStyle(
                                    isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk
                                )
                                .padding(.horizontal, TiimoSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.lavenderSurface,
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
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Text("Pinned lists appear first in your To-Do shelf.")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
        }
        .tint(TiimoColor.periwinkleAccent)
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    var saveButton: some View {
        TiimoPrimaryButton(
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
                .font(TiimoTypography.ctaLabel)
                .foregroundStyle(TiimoColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    TiimoColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(TiimoColor.destructive.opacity(0.35), lineWidth: 1)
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
                name: name,
                emoji: emoji,
                color: badgeColor,
                category: category,
                isPinned: isPinned
            )
            let didUpdate = viewModel.updateList(
                editingList,
                with: draft,
                in: modelContext
            )
            guard didUpdate else {
                validationError = "Please enter a non-empty list name."
                return
            }
            onSaved(editingList)
            dismiss()
        } else {
            guard let created = viewModel.createList(
                name: name,
                emoji: emoji,
                color: badgeColor,
                category: category,
                isPinned: isPinned,
                in: modelContext
            ) else {
                validationError = "Please enter a non-empty list name."
                return
            }
            onSaved(created)
            dismiss()
        }
    }

    func confirmDeleteList() {
        guard let editingList else {
            return
        }
        viewModel.deleteList(editingList, in: modelContext)
        onDeleted()
        dismiss()
    }
}
