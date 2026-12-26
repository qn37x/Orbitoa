import SwiftData
import SwiftUI

/// Category tags surfaced inside the Explore Routines modal sheet.
public enum ExploreRoutineCategory: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case admin = "Admin"
    case morning = "Morning"
    case focus = "Focus"
    case household = "Household"
    case study = "Study"
    case humanNeeds = "Human needs"

    public var id: String { rawValue }
}

/// Curated routine item displayed inside `ExploreRoutinesSheetView`.
public struct ExploreRoutineCardItem: Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let subtitle: String
    public let emoji: String
    public let badgeColor: NebliiBadgeColor
    public let section: TimeOfDaySection
    public let category: ExploreRoutineCategory
    public let durationMinutes: Int
    public let steps: [String]
}

/// Scrollable Explore Routines sheet with live search, category chips, and one-tap `↑` day quick-add.
public struct ExploreRoutinesSheetView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @State private var searchQuery = ""
    @State private var selectedCategory: ExploreRoutineCategory = .all
    @State private var addedIDs: Set<UUID> = []
    @State private var confirmationBanner: String?

    public let selectedDate: Date
    public let dayTitle: String
    public let onRoutineAdded: () -> Void

    public init(
        selectedDate: Date = Date(),
        dayTitle: String = "Today",
        onRoutineAdded: @escaping () -> Void = {}
    ) {
        self.selectedDate = selectedDate
        self.dayTitle = dayTitle
        self.onRoutineAdded = onRoutineAdded
    }

    private var filteredItems: [ExploreRoutineCardItem] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return Self.catalog.filter { item in
            let matchesCategory = selectedCategory == .all || item.category == selectedCategory
            guard matchesCategory else { return false }
            guard !trimmed.isEmpty else { return true }
            return item.title.lowercased().contains(trimmed)
                || item.subtitle.lowercased().contains(trimmed)
                || item.category.rawValue.lowercased().contains(trimmed)
                || item.steps.contains { $0.lowercased().contains(trimmed) }
        }
    }

    private var groupedCategories: [(ExploreRoutineCategory, [ExploreRoutineCardItem])] {
        let ordered = ExploreRoutineCategory.allCases.filter { $0 != .all }
        return ordered.compactMap { category in
            let matches = filteredItems.filter { $0.category == category }
            return matches.isEmpty ? nil : (category, matches)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            headerBar
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.top, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.sm)

            searchBar
                .padding(.horizontal, NebliiSpacing.md)
                .padding(.bottom, NebliiSpacing.sm)

            categoryStrip
                .padding(.bottom, NebliiSpacing.sm)

            if let confirmationBanner {
                confirmationPill(text: confirmationBanner)
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.bottom, NebliiSpacing.xs)
                    .nebliiAutoDismiss(id: confirmationBanner, after: .seconds(2.5)) {
                        self.confirmationBanner = nil
                    }
            }

            ScrollView {
                if groupedCategories.isEmpty {
                    emptySearchState
                } else {
                    LazyVStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                        ForEach(groupedCategories, id: \.0.id) { category, items in
                            VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
                                Text(category.rawValue)
                                    .font(NebliiTypography.sectionHeading)
                                    .foregroundStyle(NebliiColor.primaryInk)

                                ForEach(items) { item in
                                    routineCard(for: item)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, NebliiSpacing.md)
                    .padding(.bottom, NebliiSpacing.xl)
                }
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .onChange(of: addedIDs.count) { oldCount, newCount in
            if newCount > oldCount {
                NebliiHaptics.success()
            }
        }
    }

    private var headerBar: some View {
        HStack {
            Text("Explore")
                .font(NebliiTypography.displayTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            Spacer()

            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 38, height: 38)
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Explore routines")
        }
    }

    private var searchBar: some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(NebliiColor.secondaryInk)

            TextField(
                "",
                text: $searchQuery,
                prompt: Text("I am looking for").foregroundStyle(NebliiColor.secondaryInk)
            )
            .font(NebliiTypography.bodyRegular)
            .foregroundStyle(NebliiColor.primaryInk)
            .tint(NebliiColor.warmCream)
            .accessibilityLabel("Search routines")

            if !searchQuery.isEmpty {
                Button { searchQuery = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(NebliiColor.tertiaryInk)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, NebliiSpacing.md)
        .frame(height: 46)
        .background(NebliiColor.oledElevated, in: Capsule())
    }

    private var categoryStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
                ForEach(ExploreRoutineCategory.allCases) { category in
                    let isSelected = selectedCategory == category
                    Button { selectedCategory = category } label: {
                        Text(category.rawValue)
                            .font(NebliiTypography.chipLabel)
                            .foregroundStyle(isSelected ? NebliiColor.cosmicLatteInk : NebliiColor.primaryInk)
                            .padding(.horizontal, 14)
                            .frame(height: 36)
                            .background(
                                isSelected ? NebliiColor.cosmicLatte : NebliiColor.oledElevated,
                                in: Capsule()
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, NebliiSpacing.md)
        }
    }

    private func routineCard(for item: ExploreRoutineCardItem) -> some View {
        let isAdded = addedIDs.contains(item.id)
        return HStack(spacing: NebliiSpacing.sm) {
            NebliiIconBadge(icon: item.emoji, color: item.badgeColor, size: 44)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .lineLimit(1)

                Text("\(item.section.menuTitle) • \(item.durationMinutes)m • \(item.steps.count) steps")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

            Button {
                quickAddRoutine(item)
            } label: {
                Image(systemName: isAdded ? "checkmark" : "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NebliiColor.cosmicLatteInk)
                    .frame(width: 36, height: 36)
                    .background(NebliiColor.cosmicLatte, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add \(item.title) to \(dayTitle)")
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 14)
        .background(
            NebliiColor.oledSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.routineCard, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.routineCard, style: .continuous)
                .strokeBorder(NebliiColor.hairlineBorder, lineWidth: 1)
        )
    }

    private func confirmationPill(text: String) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(NebliiColor.warmCream)
            Text(text)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
            Spacer()
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.vertical, 10)
        .background(NebliiColor.oledElevated, in: Capsule())
    }

    private var emptySearchState: some View {
        VStack(spacing: NebliiSpacing.xs) {
            Text("No matching routines")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)
            Text("Try another keyword or switch category.")
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, NebliiSpacing.xxl)
    }

    private func quickAddRoutine(_ item: ExploreRoutineCardItem) {
        let dayStart = Calendar.current.startOfDay(for: selectedDate)
        let existingCount = (try? modelContext.fetchCount(FetchDescriptor<NebliiTask>())) ?? 0
        let task = NebliiTask(
            title: item.title,
            notes: item.subtitle,
            emoji: item.emoji,
            badgeColor: item.badgeColor,
            section: item.section,
            priority: .medium,
            scheduledDate: dayStart,
            startTime: nil,
            durationMinutes: max(5, item.durationMinutes),
            sortOrder: existingCount,
            categoryName: item.category.rawValue
        )
        modelContext.insert(task)
        for (index, title) in item.steps.enumerated() {
            let subtask = SubTask(title: title, isCompleted: false, sortOrder: index)
            modelContext.insert(subtask)
            task.subtasks.append(subtask)
        }
        modelContext.nebliiSave(operation: "ExploreRoutinesSheetView")
        addedIDs.insert(item.id)
        confirmationBanner = "Added \(item.title) to \(dayTitle)"
        onRoutineAdded()
    }
}

public extension ExploreRoutinesSheetView {
    static let catalog: [ExploreRoutineCardItem] = [
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000001") ?? UUID(),
            title: "Plan your day",
            subtitle: "Review anchors, pick top 3 priorities, and check calendar.",
            emoji: "🗓️",
            badgeColor: .sage,
            section: .morning,
            category: .admin,
            durationMinutes: 15,
            steps: ["Review today's calendar", "Pick top 3 priorities", "Clear inbox quick replies"]
        ),
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000002") ?? UUID(),
            title: "Wake up & sunlight",
            subtitle: "Gentle start with hydration and natural light.",
            emoji: "☀️",
            badgeColor: .butter,
            section: .morning,
            category: .morning,
            durationMinutes: 20,
            steps: ["Drink a glass of water", "Open blinds for sunlight", "Stretch for 5 minutes"]
        ),
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000003") ?? UUID(),
            title: "15 mins focus burst",
            subtitle: "Low-friction sprint to break task inertia.",
            emoji: "⚡",
            badgeColor: .cream,
            section: .day,
            category: .focus,
            durationMinutes: 15,
            steps: ["Silence phone notifications", "Set 15m timer", "Complete one concrete step"]
        ),
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000004") ?? UUID(),
            title: "Do laundry",
            subtitle: "Sort, start wash cycle, and fold clean items.",
            emoji: "🧺",
            badgeColor: .cream,
            section: .anytime,
            category: .household,
            durationMinutes: 30,
            steps: ["Gather laundry basket", "Start wash load", "Fold and put away"]
        ),
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000005") ?? UUID(),
            title: "Homework & study sprint",
            subtitle: "Structured active-recall session with a short break.",
            emoji: "📚",
            badgeColor: .sky,
            section: .day,
            category: .study,
            durationMinutes: 35,
            steps: ["Gather notes & outline", "25m focused study", "5m stretch & water"]
        ),
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000006") ?? UUID(),
            title: "SPF & skincare check",
            subtitle: "Quick daily skin care and hydration pause.",
            emoji: "🧴",
            badgeColor: .cream,
            section: .morning,
            category: .humanNeeds,
            durationMinutes: 10,
            steps: ["Cleanse & moisturize", "Apply SPF", "Refill water bottle"]
        ),
        ExploreRoutineCardItem(
            id: UUID(uuidString: "33333333-3333-4333-8333-000000000007") ?? UUID(),
            title: "Breakfast & fuel",
            subtitle: "Unrushed meal and morning beverage before deep work.",
            emoji: "🥐",
            badgeColor: .peach,
            section: .morning,
            category: .humanNeeds,
            durationMinutes: 25,
            steps: ["Prepare balanced breakfast", "Brew coffee or tea", "Eat away from screens"]
        )
    ]
}
