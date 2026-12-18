import SwiftData
import SwiftUI

/// Horizontal scrollable list switcher (`To-do`, custom lists like `Cleaning`, and trailing `+` to create a list).
struct TodoListsHeaderBar: View {
    let lists: [TaskList]
    let selectedListID: UUID?
    let onSelectList: (UUID?) -> Void
    let onAddList: () -> Void
    let onEditList: (TaskList) -> Void
    let onDeleteList: (TaskList) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .center, spacing: OrbitoaSpacing.md) {
                listTabButton(title: "To-do", isSelected: selectedListID == nil) {
                    onSelectList(nil)
                }

                ForEach(lists) { list in
                    listTabButton(title: list.name, isSelected: selectedListID == list.id) {
                        onSelectList(list.id)
                    }
                    .contextMenu {
                        Button {
                            onEditList(list)
                        } label: {
                            Label("Edit List", systemImage: "pencil")
                        }

                        Button(role: .destructive) {
                            onDeleteList(list)
                        } label: {
                            Label("Delete List", systemImage: "trash")
                        }
                    }
                }

                Button(action: onAddList) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(OrbitoaColor.warmCream)
                        .frame(width: 30, height: 30)
                        .background(OrbitoaColor.oledElevated, in: Circle())
                        .overlay(
                            Circle().strokeBorder(OrbitoaColor.warmCream.opacity(0.35), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Create new list")
                .accessibilityHint("Opens the new list editor")
            }
            .padding(.trailing, OrbitoaSpacing.xs)
        }
    }

    private func listTabButton(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(
                    isSelected
                        ? OrbitoaTypography.displayTitle
                        : .system(size: 30, weight: .regular)
                )
                .foregroundStyle(
                    isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.primaryInk.opacity(0.55)
                )
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Sheet opened from `Edit lists` in the native `...` menu for managing custom lists.
struct TodoEditListsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let lists: [TaskList]
    let onAddList: () -> Void
    let onEditList: (TaskList) -> Void
    let onDeleteList: (TaskList) -> Void

    var body: some View {
        NavigationStack {
            List {
                Section("Default") {
                    HStack(spacing: OrbitoaSpacing.sm) {
                        Image(systemName: "checklist")
                            .foregroundStyle(OrbitoaColor.warmCream)
                        Text("To-do")
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(OrbitoaColor.primaryInk)
                        Spacer()
                        Text("Default")
                            .font(OrbitoaTypography.caption)
                            .foregroundStyle(OrbitoaColor.tertiaryInk)
                    }
                    .listRowBackground(OrbitoaColor.oledSurface)
                }

                Section("Your lists") {
                    if lists.isEmpty {
                        Text("No custom lists yet. Tap New List to create one.")
                            .font(OrbitoaTypography.cardSubtitle)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                            .listRowBackground(OrbitoaColor.oledSurface)
                    } else {
                        ForEach(lists) { list in
                            HStack(spacing: OrbitoaSpacing.sm) {
                                Text(list.emoji)
                                Text(list.name)
                                    .font(OrbitoaTypography.cardTitle)
                                    .foregroundStyle(OrbitoaColor.primaryInk)
                                Spacer()
                                Button {
                                    onEditList(list)
                                } label: {
                                    Image(systemName: "pencil")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(OrbitoaColor.secondaryInk)
                                }
                                .buttonStyle(.plain)
                            }
                            .listRowBackground(OrbitoaColor.oledSurface)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    onDeleteList(list)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(OrbitoaColor.canvas.ignoresSafeArea())
            .navigationTitle("Edit lists")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        dismiss()
                        onAddList()
                    } label: {
                        Label("New List", systemImage: "plus")
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
