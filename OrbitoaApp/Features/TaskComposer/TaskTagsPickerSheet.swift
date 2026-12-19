import SwiftUI

/// Preset tag option rendered inside the bottom Tags sheet.
struct OrbitoaTagPreset: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let emoji: String
    let name: String

    var displayText: String {
        "\(emoji) \(name)"
    }

    static let defaults: [OrbitoaTagPreset] = [
        OrbitoaTagPreset(id: "admin", emoji: "📁", name: "Admin"),
        OrbitoaTagPreset(id: "hobby", emoji: "🎨", name: "Hobby"),
        OrbitoaTagPreset(id: "work", emoji: "💻", name: "Work"),
        OrbitoaTagPreset(id: "self-care", emoji: "🧘", name: "Self care"),
        OrbitoaTagPreset(id: "household", emoji: "🧺", name: "Household"),
        OrbitoaTagPreset(id: "social", emoji: "👯", name: "Social"),
        OrbitoaTagPreset(id: "study", emoji: "📚", name: "Study"),
        OrbitoaTagPreset(id: "commute", emoji: "🚙", name: "Commute"),
        OrbitoaTagPreset(id: "relationships", emoji: "💕", name: "Relationships"),
        OrbitoaTagPreset(id: "pets", emoji: "🐶", name: "Pets"),
        OrbitoaTagPreset(id: "exercise", emoji: "🏃", name: "Exercise"),
        OrbitoaTagPreset(id: "health", emoji: "🧠", name: "Health"),
        OrbitoaTagPreset(id: "preparation", emoji: "🔔", name: "Preparation"),
        OrbitoaTagPreset(id: "human-needs", emoji: "🚰", name: "Human needs")
    ]

    /// Suggests the best matching tag for a task title.
    static func suggest(for title: String) -> String {
        let lower = title.lowercased()
        if lower.contains("email") || lower.contains("bill") || lower.contains("tax") || lower.contains("paper") {
            return "Admin"
        }
        if lower.contains("clean") || lower.contains("trash") || lower.contains("laundry") || lower.contains("dish") {
            return "Household"
        }
        if lower.contains("gym") || lower.contains("run") || lower.contains("walk") || lower.contains("workout") {
            return "Exercise"
        }
        if lower.contains("study") || lower.contains("read") || lower.contains("exam") || lower.contains("course") {
            return "Study"
        }
        if lower.contains("dog") || lower.contains("cat") || lower.contains("vet") || lower.contains("pet") {
            return "Pets"
        }
        if lower.contains("doctor") || lower.contains("med") || lower.contains("sleep") || lower.contains("therapy") {
            return "Health"
        }
        if lower.contains("water") || lower.contains("eat") || lower.contains("breakfast") || lower.contains("lunch") {
            return "Human needs"
        }
        return "Work"
    }
}

/// Centered wrapping flow layout for tag pills matching the reference Tags sheet.
struct OrbitoaTagFlowLayout: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 340
        let rows = computeRows(maxWidth: maxWidth, subviews: subviews)
        let totalHeight = rows.reduce(0 as CGFloat) { acc, row in
            acc + row.height
        } + CGFloat(max(0, rows.count - 1)) * spacing
        return CGSize(width: maxWidth, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = computeRows(maxWidth: bounds.width, subviews: subviews)
        var currentY = bounds.minY
        for row in rows {
            var currentX = bounds.minX + max(0, (bounds.width - row.width) / 2)
            for item in row.items {
                item.subview.place(
                    at: CGPoint(x: currentX, y: currentY + (row.height - item.size.height) / 2),
                    proposal: ProposedViewSize(item.size)
                )
                currentX += item.size.width + spacing
            }
            currentY += row.height + spacing
        }
    }

    private struct RowItem {
        let subview: LayoutSubview
        let size: CGSize
    }

    private struct Row {
        var items: [RowItem] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func computeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let neededWidth = current.items.isEmpty ? size.width : current.width + spacing + size.width
            if neededWidth > maxWidth, !current.items.isEmpty {
                rows.append(current)
                current = Row(items: [RowItem(subview: subview, size: size)], width: size.width, height: size.height)
            } else {
                current.items.append(RowItem(subview: subview, size: size))
                current.width = neededWidth
                current.height = max(current.height, size.height)
            }
        }
        if !current.items.isEmpty {
            rows.append(current)
        }
        return rows
    }
}

/// Half-height native iOS 26 Tags picker sheet opened from the `+` button in "Add task".
struct TaskTagsPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedCategory: String?
    let taskTitle: String

    @State private var isEditingTags = false
    @State private var isShowingNewTagAlert = false
    @State private var newTagDraft = ""
    @State private var customTags: [String] = []

    private static let customTagsDefaultsKey = "orbitoa.custom_tags.v1"

    var body: some View {
        VStack(spacing: OrbitoaSpacing.lg) {
            topActionBar

            ScrollView(showsIndicators: false) {
                OrbitoaTagFlowLayout(spacing: 10) {
                    ForEach(OrbitoaTagPreset.defaults) { preset in
                        tagPill(emoji: preset.emoji, name: preset.name, isRemovable: false)
                    }

                    ForEach(customTags, id: \.self) { custom in
                        tagPill(emoji: "🏷️", name: custom, isRemovable: isEditingTags)
                    }
                }
                .padding(.vertical, OrbitoaSpacing.xs)
            }

            bottomActionBar
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.lg)
        .padding(.bottom, OrbitoaSpacing.md)
        .background(OrbitoaColor.hex("#0B0B0D").ignoresSafeArea())
        .preferredColorScheme(.dark)
        .onAppear {
            customTags = UserDefaults.standard.stringArray(forKey: Self.customTagsDefaultsKey) ?? []
        }
        .alert("New tag", isPresented: $isShowingNewTagAlert) {
            TextField("Tag name", text: $newTagDraft)
            Button("Add") {
                addCustomTag()
            }
            Button("Cancel", role: .cancel) {
                newTagDraft = ""
            }
        } message: {
            Text("Create a custom tag to organize your tasks.")
        }
    }
}

private extension TaskTagsPickerSheet {
    var topActionBar: some View {
        HStack {
            Button {
                selectedCategory = OrbitoaTagPreset.suggest(for: taskTitle)
            } label: {
                HStack(spacing: 6) {
                    Text("Suggest a tag")
                        .font(.system(size: 14, weight: .semibold))
                    Image(systemName: "sparkles")
                        .font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Color.white.opacity(0.1), in: Capsule())
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, 16)
                    .frame(height: 36)
                    .background(Color.white.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    var bottomActionBar: some View {
        HStack {
            Button {
                isEditingTags.toggle()
            } label: {
                Text(isEditingTags ? "Done editing" : "Edit tags")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                newTagDraft = ""
                isShowingNewTagAlert = true
            } label: {
                HStack(spacing: 6) {
                    Text("New tag")
                        .font(.system(size: 14, weight: .semibold))
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, 16)
                .frame(height: 38)
                .overlay(Capsule().strokeBorder(Color.white.opacity(0.24), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    func tagPill(emoji: String, name: String, isRemovable: Bool) -> some View {
        let isSelected = selectedCategory?.localizedCaseInsensitiveCompare(name) == .orderedSame
        return Button {
            if isRemovable {
                removeCustomTag(name)
            } else if isSelected {
                selectedCategory = nil
            } else {
                selectedCategory = name
            }
        } label: {
            HStack(spacing: 6) {
                Text(emoji)
                    .font(.system(size: 15))
                Text(name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                if isRemovable {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(OrbitoaColor.destructive)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(
                isSelected ? OrbitoaColor.warmCream : Color.white.opacity(0.06),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    isSelected ? OrbitoaColor.warmCream : Color.white.opacity(0.22),
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
    }

    func addCustomTag() {
        let trimmed = newTagDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        if !customTags.contains(where: { $0.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }) {
            customTags.append(trimmed)
            UserDefaults.standard.set(customTags, forKey: Self.customTagsDefaultsKey)
        }
        selectedCategory = trimmed
        newTagDraft = ""
    }

    func removeCustomTag(_ name: String) {
        customTags.removeAll { $0.localizedCaseInsensitiveCompare(name) == .orderedSame }
        UserDefaults.standard.set(customTags, forKey: Self.customTagsDefaultsKey)
        if selectedCategory?.localizedCaseInsensitiveCompare(name) == .orderedSame {
            selectedCategory = nil
        }
    }
}
