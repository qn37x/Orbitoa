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
            HStack(alignment: .center, spacing: LiviiSpacing.md) {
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
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(LiviiColor.cosmicLatteInk)
                        .frame(width: 28, height: 28)
                        .background(LiviiColor.cosmicLatte, in: Circle())
                }
                .buttonStyle(.plain)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Create new list")
                .accessibilityHint("Opens the new list editor")
            }
            .padding(.trailing, LiviiSpacing.xs)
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
                        ? LiviiTypography.todoListHeaderActive
                        : LiviiTypography.todoListHeaderInactive
                )
                .foregroundStyle(
                    isSelected ? LiviiColor.primaryInk : LiviiColor.primaryInk.opacity(0.45)
                )
                .lineLimit(1)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}
