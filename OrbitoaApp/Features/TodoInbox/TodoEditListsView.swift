import SwiftData
import SwiftUI

/// Pure-black OLED Edit Lists screen (Screen 03) with grouped card, list descriptions, and drag reordering.
public struct TodoEditListsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private let lists: [TaskList]
    private let onAddList: () -> Void
    private let onEditList: (TaskList) -> Void
    private let onDeleteList: (TaskList) -> Void
    private let onReorderLists: ([TaskList]) -> Void

    @State private var orderedLists: [TaskList]

    public init(
        lists: [TaskList],
        onAddList: @escaping () -> Void,
        onEditList: @escaping (TaskList) -> Void,
        onDeleteList: @escaping (TaskList) -> Void,
        onReorderLists: @escaping ([TaskList]) -> Void
    ) {
        self.lists = lists
        self.onAddList = onAddList
        self.onEditList = onEditList
        self.onDeleteList = onDeleteList
        self.onReorderLists = onReorderLists
        _orderedLists = State(initialValue: lists)
    }

    public var body: some View {
        VStack(spacing: 0) {
            topNavigationBar
            groupedListsContent
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
        .onChange(of: lists.map(\.id)) { _, _ in
            orderedLists = lists
        }
    }
}

private extension TodoEditListsView {
    var topNavigationBar: some View {
        HStack {
            circularToolbarButton(systemImage: "chevron.left", label: "Back") {
                dismiss()
            }

            Spacer()

            Text("Edit lists")
                .font(OrbitoaTypography.screenNavTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer()

            circularToolbarButton(systemImage: "plus", label: "New list") {
                onAddList()
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.xs)
        .padding(.bottom, OrbitoaSpacing.md)
    }

    func circularToolbarButton(
        systemImage: String,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(width: 44, height: 44)
                .background(
                    reduceTransparency ? OrbitoaColor.oledElevated : OrbitoaColor.oledElevated.opacity(0.85),
                    in: Circle()
                )
                .overlay(
                    Circle().strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    var groupedListsContent: some View {
        ScrollView {
            VStack(spacing: 0) {
                defaultTodoRow

                ForEach(Array(orderedLists.enumerated()), id: \.element.id) { index, list in
                    Divider()
                        .overlay(OrbitoaColor.hairlineBorder)
                        .padding(.horizontal, OrbitoaSpacing.md)

                    customListRow(list: list, index: index)
                }
            }
            .background(
                OrbitoaColor.elevatedSurface,
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(OrbitoaColor.hairlineBorder, lineWidth: 1)
            )
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.top, OrbitoaSpacing.xs)
        }
    }

    var defaultTodoRow: some View {
        HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            Text("To-do")
                .font(OrbitoaTypography.editListRowTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer()

            Image(systemName: "line.3.horizontal")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, OrbitoaSpacing.lg)
        .padding(.vertical, OrbitoaSpacing.md)
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("To-do default list")
    }

    func customListRow(list: TaskList, index: Int) -> some View {
        let trimmedDetails = TodoOrganizationEngine.normalizedNonEmpty(list.details)
        return HStack(alignment: .center, spacing: OrbitoaSpacing.sm) {
            Button {
                onEditList(list)
            } label: {
                VStack(alignment: .leading, spacing: 6) {
                    Text(list.name)
                        .font(OrbitoaTypography.editListRowTitle)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .multilineTextAlignment(.leading)

                    if let trimmedDetails {
                        Text(trimmedDetails)
                            .font(OrbitoaTypography.cardSubtitle)
                            .foregroundStyle(OrbitoaColor.secondaryInk)
                            .lineSpacing(2)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            reorderMenuButton(for: list, at: index)
        }
        .padding(.horizontal, OrbitoaSpacing.lg)
        .padding(.vertical, OrbitoaSpacing.md)
        .contextMenu {
            Button {
                onEditList(list)
            } label: {
                Label("Edit List", systemImage: "pencil")
            }

            if index > 0 {
                Button {
                    moveList(from: index, to: index - 1)
                } label: {
                    Label("Move Up", systemImage: "arrow.up")
                }
            }

            if index < orderedLists.count - 1 {
                Button {
                    moveList(from: index, to: index + 1)
                } label: {
                    Label("Move Down", systemImage: "arrow.down")
                }
            }

            Divider()

            Button(role: .destructive) {
                onDeleteList(list)
            } label: {
                Label("Delete List", systemImage: "trash")
            }
        }
    }

    func reorderMenuButton(for list: TaskList, at index: Int) -> some View {
        Menu {
            if index > 0 {
                Button {
                    moveList(from: index, to: index - 1)
                } label: {
                    Label("Move Up", systemImage: "arrow.up")
                }
            }
            if index < orderedLists.count - 1 {
                Button {
                    moveList(from: index, to: index + 1)
                } label: {
                    Label("Move Down", systemImage: "arrow.down")
                }
            }
            Button {
                onEditList(list)
            } label: {
                Label("Edit List", systemImage: "pencil")
            }
            Divider()
            Button(role: .destructive) {
                onDeleteList(list)
            } label: {
                Label("Delete List", systemImage: "trash")
            }
        } label: {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(OrbitoaColor.tertiaryInk)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Reorder or edit \(list.name)")
    }

    func moveList(from sourceIndex: Int, to destinationIndex: Int) {
        guard orderedLists.indices.contains(sourceIndex),
              orderedLists.indices.contains(destinationIndex),
              sourceIndex != destinationIndex else {
            return
        }
        let moved = orderedLists.remove(at: sourceIndex)
        orderedLists.insert(moved, at: destinationIndex)
        onReorderLists(orderedLists)
    }
}

#Preview("Edit Lists") {
    let cleaning = TaskList(
        name: "Cleaning",
        details: "Specific cleaning and reset tasks, such as laundry, dishes, vacuuming, "
            + "wiping surfaces, bathroom cleaning, taking out trash, tidying, and decluttering.",
        emoji: "🧽",
        badgeColor: .sky,
        category: "Home",
        sortOrder: 0
    )
    return TodoEditListsView(
        lists: [cleaning],
        onAddList: {},
        onEditList: { _ in },
        onDeleteList: { _ in },
        onReorderLists: { _ in }
    )
}
