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
    @State private var badgeColor: YolloaBadgeColor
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
                VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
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
                .padding(YolloaSpacing.md)
            }
            .background(YolloaColor.canvas.ignoresSafeArea())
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
        HStack(spacing: YolloaSpacing.md) {
            YolloaIconBadge(
                icon: TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "📋",
                color: badgeColor,
                size: 52
            )

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text(TodoOrganizationEngine.validateListName(name) ?? "Untitled list")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(1)

                HStack(spacing: YolloaSpacing.xs) {
                    Text(TodoOrganizationEngine.normalizedNonEmpty(category) ?? "General")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)

                    if isPinned {
                        Label("Pinned", systemImage: "pin.fill")
                            .font(YolloaTypography.caption)
                            .foregroundStyle(YolloaColor.periwinkleAccent)
                    }
                }
            }

            Spacer()
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("List preview")
    }

    var nameSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("List Name")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            TextField("e.g. Errands, Creative Projects", text: $name)
                .font(YolloaTypography.cardSubtitle)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 48)
                .yolloaCardStyle(cornerRadius: YolloaRadius.md)
                .accessibilityLabel("List name")
                .onChange(of: name) { _, _ in
                    if validationError != nil {
                        validationError = nil
                    }
                }

            if let validationError {
                Text(validationError)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.destructive)
            }
        }
    }

    var emojiSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            HStack {
                Text("Emoji")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Spacer()
                TextField("Custom", text: $emoji)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, YolloaSpacing.xs)
                    .frame(minWidth: 56, minHeight: 44)
                    .yolloaCardStyle(cornerRadius: YolloaRadius.sm)
                    .accessibilityLabel("Custom emoji")
            }

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: YolloaSpacing.xs), count: 6),
                spacing: YolloaSpacing.xs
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
                    isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                    in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                        .strokeBorder(
                            isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
                            lineWidth: isSelected ? 2 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Emoji \(item)")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    var colorSwatchesSection: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Badge Color")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: YolloaSpacing.xs), count: 4),
                spacing: YolloaSpacing.xs
            ) {
                ForEach(YolloaBadgeColor.allCases) { swatch in
                    colorSwatchButton(for: swatch)
                }
            }
        }
    }

    func colorSwatchButton(for swatch: YolloaBadgeColor) -> some View {
        let isSelected = badgeColor == swatch
        return Button {
            selectWithOptionalMotion {
                badgeColor = swatch
            }
        } label: {
            HStack(spacing: YolloaSpacing.xxs) {
                Circle()
                    .fill(swatch.fillColor)
                    .frame(width: 20, height: 20)
                    .overlay(
                        Circle().strokeBorder(YolloaColor.divider, lineWidth: 1)
                    )
                Text(swatch.displayName)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .lineLimit(1)
            }
            .padding(.horizontal, YolloaSpacing.xs)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                isSelected ? YolloaColor.lavenderSurface : YolloaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                    .strokeBorder(
                        isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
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
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            Text("Category Tag")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            TextField("Category (e.g. Life, Work)", text: $category)
                .font(YolloaTypography.cardSubtitle)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 48)
                .yolloaCardStyle(cornerRadius: YolloaRadius.md)
                .accessibilityLabel("Category tag")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: YolloaSpacing.xs) {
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
                                        ? YolloaTypography.caption.weight(.bold)
                                        : YolloaTypography.caption
                                )
                                .foregroundStyle(
                                    isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk
                                )
                                .padding(.horizontal, YolloaSpacing.sm)
                                .frame(minHeight: 44)
                                .background(
                                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface,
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
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Text("Pinned lists appear first in your To-Do shelf.")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
        .tint(YolloaColor.periwinkleAccent)
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    var saveButton: some View {
        YolloaPrimaryButton(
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
                .font(YolloaTypography.ctaLabel)
                .foregroundStyle(YolloaColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(
                    YolloaColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(YolloaColor.destructive.opacity(0.35), lineWidth: 1)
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
