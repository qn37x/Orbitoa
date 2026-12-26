import SwiftData
import SwiftUI

/// Simplified, card-based modal sheet for creating, editing, pinning, or deleting a `TaskList`.
public struct TodoListEditorSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let viewModel: TodoInboxViewModel
    private let editingList: TaskList?
    private let availableCategories: [String]
    private let onSaved: (TaskList?) -> Void
    private let onDeleted: () -> Void

    @State private var name: String
    @State private var details: String
    @State private var emoji: String
    @State private var badgeColor: NebliiBadgeColor
    @State private var selectedCategory: String?
    @State private var isPinned: Bool
    @State private var hasCustomVisual: Bool
    @State private var isShowingVisualsSheet = false
    @State private var isShowingTagsSheet = false
    @State private var showDeleteConfirmation = false
    @State private var validationError: String?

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
        let initialCategory = TodoOrganizationEngine.normalizedNonEmpty(editingList?.category) ?? "General"
        _selectedCategory = State(initialValue: initialCategory)
        _isPinned = State(initialValue: editingList?.isPinned ?? false)
        _hasCustomVisual = State(initialValue: true)
    }

    public var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: NebliiSpacing.md) {
                    titleAndVisualCard
                    optionsCard
                    descriptionCard
                    tagsActionRow

                    if let validationError {
                        Label(validationError, systemImage: "exclamationmark.triangle.fill")
                            .font(NebliiTypography.caption)
                            .foregroundStyle(NebliiColor.destructive)
                            .padding(.horizontal, NebliiSpacing.xs)
                    }

                    if editingList != nil {
                        deleteListButton
                            .padding(.top, NebliiSpacing.sm)
                    }
                }
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.xs)
                .padding(.bottom, NebliiSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .sheet(isPresented: $isShowingVisualsSheet) {
            TaskVisualsPickerSheet(
                selectedEmoji: $emoji,
                selectedBadgeColor: $badgeColor,
                hasCustomVisual: $hasCustomVisual
            )
        }
        .sheet(isPresented: $isShowingTagsSheet) {
            TaskTagsPickerSheet(selectedCategory: $selectedCategory, taskTitle: name)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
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

private extension TodoListEditorSheet {
    var canSave: Bool {
        TodoOrganizationEngine.validateListName(name) != nil
    }

    var resolvedCategory: String {
        TodoOrganizationEngine.normalizedNonEmpty(selectedCategory) ?? "General"
    }

    var resolvedEmoji: String {
        TodoOrganizationEngine.normalizedNonEmpty(emoji) ?? "📋"
    }

    var topNavigationBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel and close list editor")

            Spacer()

            Text(editingList == nil ? "New list" : "Edit list")
                .font(NebliiTypography.modalNavTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            Spacer()

            Button(action: saveList) {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(canSave ? NebliiColor.cosmicLatteInk : NebliiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(canSave ? NebliiColor.cosmicLatte : NebliiColor.oledElevated)
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
            .accessibilityLabel(editingList == nil ? "Create list" : "Save changes")
        }
    }

    var titleAndVisualCard: some View {
        HStack(spacing: NebliiSpacing.sm) {
            TextField(
                "",
                text: $name,
                prompt: Text("List name").foregroundStyle(NebliiColor.tertiaryInk)
            )
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(NebliiColor.primaryInk)
            .tint(NebliiColor.warmCream)
            .submitLabel(.done)
            .accessibilityLabel("List name")
            .onChange(of: name) { _, _ in
                if validationError != nil {
                    validationError = nil
                }
            }

            Button {
                NebliiHaptics.selection()
                isShowingVisualsSheet = true
            } label: {
                Circle()
                    .fill(badgeColor.fillColor)
                    .frame(width: 40, height: 40)
                    .overlay {
                        Text(resolvedEmoji)
                            .font(.system(size: 19))
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose list icon and color")
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 14)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    var optionsCard: some View {
        HStack {
            Text("Pin to top")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(NebliiColor.primaryInk)

            Spacer()

            Toggle("Pin to top", isOn: $isPinned)
                .labelsHidden()
                .tint(NebliiColor.warmCream)
                .onChange(of: isPinned) { _, _ in
                    NebliiHaptics.selection()
                }
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 12)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    var descriptionCard: some View {
        TextField(
            "",
            text: $details,
            prompt: Text("Write a short description...").foregroundStyle(NebliiColor.tertiaryInk),
            axis: .vertical
        )
        .font(.system(size: 16))
        .foregroundStyle(NebliiColor.primaryInk)
        .tint(NebliiColor.warmCream)
        .lineLimit(4...8)
        .padding(NebliiSpacing.md)
        .frame(minHeight: 110, alignment: .topLeading)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityLabel("List description")
    }

    var tagsActionRow: some View {
        HStack(spacing: NebliiSpacing.sm) {
            Button {
                NebliiHaptics.selection()
                isShowingTagsSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(NebliiColor.invertedInk)
                    .frame(width: 44, height: 44)
                    .background(NebliiColor.warmCream, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose category tag")

            Button {
                NebliiHaptics.selection()
                isShowingTagsSheet = true
            } label: {
                HStack(spacing: 6) {
                    Text(tagEmoji(for: resolvedCategory))
                    Text(resolvedCategory)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(NebliiColor.oledSurface, in: Capsule())
                .overlay(Capsule().strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Category \(resolvedCategory)")
        }
        .padding(.top, NebliiSpacing.xs)
    }

    var deleteListButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Delete list", systemImage: "trash")
                .font(NebliiTypography.ctaLabel)
                .foregroundStyle(NebliiColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(NebliiColor.oledSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(NebliiColor.destructive.opacity(0.35), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete list")
        .accessibilityHint("Deletes this list and keeps its tasks in your inbox")
    }

    func tagEmoji(for category: String) -> String {
        NebliiTagPreset.defaults.first {
            $0.name.localizedCaseInsensitiveCompare(category) == .orderedSame
        }?.emoji ?? "🏷️"
    }

    func saveList() {
        if let editingList {
            let draft = TodoListDraft(
                name: name, details: details, emoji: resolvedEmoji,
                color: badgeColor, category: resolvedCategory, isPinned: isPinned
            )
            guard viewModel.updateList(editingList, with: draft, in: modelContext) else {
                NebliiHaptics.error()
                validationError = "Please enter a non-empty list name."
                return
            }
            NebliiHaptics.success()
            onSaved(editingList)
            dismiss()
        } else {
            guard let created = viewModel.createList(
                name: name, details: details, emoji: resolvedEmoji, color: badgeColor,
                category: resolvedCategory, isPinned: isPinned, in: modelContext
            ) else {
                NebliiHaptics.error()
                validationError = "Please enter a non-empty list name."
                return
            }
            NebliiHaptics.success()
            onSaved(created)
            dismiss()
        }
    }

    func confirmDeleteList() {
        guard let editingList else { return }
        NebliiHaptics.warning()
        viewModel.deleteList(editingList, in: modelContext)
        onDeleted()
        dismiss()
    }
}
