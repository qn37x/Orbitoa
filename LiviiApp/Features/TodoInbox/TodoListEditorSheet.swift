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
    @State private var badgeColor: LiviiBadgeColor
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
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.md)
                .padding(.bottom, LiviiSpacing.sm)

            ScrollView {
                VStack(alignment: .leading, spacing: LiviiSpacing.md) {
                    titleAndVisualCard
                    optionsCard
                    descriptionCard
                    tagsActionRow

                    if let validationError {
                        Label(validationError, systemImage: "exclamationmark.triangle.fill")
                            .font(LiviiTypography.caption)
                            .foregroundStyle(LiviiColor.destructive)
                            .padding(.horizontal, LiviiSpacing.xs)
                    }

                    if editingList != nil {
                        deleteListButton
                            .padding(.top, LiviiSpacing.sm)
                    }
                }
                .padding(.horizontal, LiviiSpacing.md)
                .padding(.top, LiviiSpacing.xs)
                .padding(.bottom, LiviiSpacing.xl)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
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
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel and close list editor")

            Spacer()

            Text(editingList == nil ? "New list" : "Edit list")
                .font(LiviiTypography.modalNavTitle)
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer()

            Button(action: saveList) {
                Image(systemName: "checkmark")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(canSave ? LiviiColor.cosmicLatteInk : LiviiColor.tertiaryInk)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle().fill(canSave ? LiviiColor.cosmicLatte : LiviiColor.oledElevated)
                    )
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
            .accessibilityLabel(editingList == nil ? "Create list" : "Save changes")
        }
    }

    var titleAndVisualCard: some View {
        HStack(spacing: LiviiSpacing.sm) {
            TextField(
                "",
                text: $name,
                prompt: Text("List name").foregroundStyle(LiviiColor.tertiaryInk)
            )
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(LiviiColor.primaryInk)
            .tint(LiviiColor.warmCream)
            .submitLabel(.done)
            .accessibilityLabel("List name")
            .onChange(of: name) { _, _ in
                if validationError != nil {
                    validationError = nil
                }
            }

            Button {
                LiviiHaptics.selection()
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
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, 14)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    var optionsCard: some View {
        HStack {
            Text("Pin to top")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer()

            Toggle("Pin to top", isOn: $isPinned)
                .labelsHidden()
                .tint(LiviiColor.warmCream)
                .onChange(of: isPinned) { _, _ in
                    LiviiHaptics.selection()
                }
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.vertical, 12)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    var descriptionCard: some View {
        TextField(
            "",
            text: $details,
            prompt: Text("Write a short description...").foregroundStyle(LiviiColor.tertiaryInk),
            axis: .vertical
        )
        .font(.system(size: 16))
        .foregroundStyle(LiviiColor.primaryInk)
        .tint(LiviiColor.warmCream)
        .lineLimit(4...8)
        .padding(LiviiSpacing.md)
        .frame(minHeight: 110, alignment: .topLeading)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityLabel("List description")
    }

    var tagsActionRow: some View {
        HStack(spacing: LiviiSpacing.sm) {
            Button {
                LiviiHaptics.selection()
                isShowingTagsSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(LiviiColor.invertedInk)
                    .frame(width: 44, height: 44)
                    .background(LiviiColor.warmCream, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose category tag")

            Button {
                LiviiHaptics.selection()
                isShowingTagsSheet = true
            } label: {
                HStack(spacing: 6) {
                    Text(tagEmoji(for: resolvedCategory))
                    Text(resolvedCategory)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(LiviiColor.primaryInk)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .padding(.horizontal, 14)
                .frame(height: 38)
                .background(LiviiColor.oledSurface, in: Capsule())
                .overlay(Capsule().strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Category \(resolvedCategory)")
        }
        .padding(.top, LiviiSpacing.xs)
    }

    var deleteListButton: some View {
        Button(role: .destructive) {
            showDeleteConfirmation = true
        } label: {
            Label("Delete list", systemImage: "trash")
                .font(LiviiTypography.ctaLabel)
                .foregroundStyle(LiviiColor.destructive)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(LiviiColor.oledSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(LiviiColor.destructive.opacity(0.35), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Delete list")
        .accessibilityHint("Deletes this list and keeps its tasks in your inbox")
    }

    func tagEmoji(for category: String) -> String {
        LiviiTagPreset.defaults.first {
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
                LiviiHaptics.error()
                validationError = "Please enter a non-empty list name."
                return
            }
            LiviiHaptics.success()
            onSaved(editingList)
            dismiss()
        } else {
            guard let created = viewModel.createList(
                name: name, details: details, emoji: resolvedEmoji, color: badgeColor,
                category: resolvedCategory, isPinned: isPinned, in: modelContext
            ) else {
                LiviiHaptics.error()
                validationError = "Please enter a non-empty list name."
                return
            }
            LiviiHaptics.success()
            onSaved(created)
            dismiss()
        }
    }

    func confirmDeleteList() {
        guard let editingList else { return }
        LiviiHaptics.warning()
        viewModel.deleteList(editingList, in: modelContext)
        onDeleted()
        dismiss()
    }
}
