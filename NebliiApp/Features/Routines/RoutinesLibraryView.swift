import SwiftData
import SwiftUI

/// Primary Routines library for exploring curated templates, filtering, and managing custom routines.
public struct RoutinesLibraryView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \RoutineTemplate.title) private var allRoutines: [RoutineTemplate]

    @State private var fallbackViewModel = RoutinesViewModel()
    private let injectedViewModel: RoutinesViewModel?
    public let onSelectRoutine: ((UUID) -> Void)?

    public init(
        viewModel: RoutinesViewModel? = nil,
        onSelectRoutine: ((UUID) -> Void)? = nil
    ) {
        self.injectedViewModel = viewModel
        self.onSelectRoutine = onSelectRoutine
    }

    private var activeViewModel: RoutinesViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    private var filteredRoutines: [RoutineTemplate] {
        activeViewModel.filteredRoutines(from: allRoutines)
    }

    private var filteredBlueprints: [RoutineLibraryTemplate] {
        activeViewModel.filteredBlueprints()
    }

    private var isEditorPresented: Binding<Bool> {
        Binding(
            get: { activeViewModel.isShowingEditor },
            set: { activeViewModel.isShowingEditor = $0 }
        )
    }

    private var searchQueryBinding: Binding<String> {
        Binding(
            get: { activeViewModel.searchQuery },
            set: { activeViewModel.searchQuery = $0 }
        )
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                headerRow
                if let message = activeViewModel.statusMessage {
                    statusBanner(message: message)
                        .nebliiAutoDismiss(id: message, after: .seconds(3.5)) {
                            activeViewModel.statusMessage = nil
                        }
                }
                searchBar
                sectionFilterRow
                yourRoutinesSection
                exploreTemplatesSection
            }
            .padding(NebliiSpacing.md)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .sheet(isPresented: isEditorPresented) {
            RoutineEditorView(
                existingRoutine: activeViewModel.editingRoutine,
                viewModel: activeViewModel
            )
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: NebliiSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Routines")
                    .font(NebliiTypography.displayTitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                Text("Predictable anchors for calmer days")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

            Button {
                activeViewModel.beginCreateRoutine()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                    Text("New Routine")
                        .font(NebliiTypography.caption)
                        .fontWeight(.bold)
                }
                .foregroundStyle(NebliiColor.invertedInk)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 44)
                .background(NebliiColor.primaryInk, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New Routine")
            .accessibilityHint("Opens the custom routine builder")
        }
    }

    private var searchBar: some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(NebliiColor.tertiaryInk)
                .accessibilityHidden(true)

            TextField("Search routines or steps", text: searchQueryBinding)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.primaryInk)
                .accessibilityLabel("Search routines")

            if !activeViewModel.searchQuery.isEmpty {
                Button {
                    activeViewModel.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(NebliiColor.tertiaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, NebliiSpacing.sm)
        .padding(.trailing, NebliiSpacing.xxs)
        .frame(minHeight: 44)
        .nebliiCardStyle(cornerRadius: NebliiRadius.pill)
    }

    private var sectionFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
                filterChip(
                    title: "All",
                    isSelected: activeViewModel.selectedSectionFilter == nil
                ) {
                    updateSectionFilter(nil)
                }

                ForEach([TimeOfDaySection.morning, .day, .evening, .anytime]) { section in
                    filterChip(
                        title: section.displayTitle.capitalized,
                        isSelected: activeViewModel.selectedSectionFilter == section
                    ) {
                        updateSectionFilter(section)
                    }
                }

                filterChip(
                    title: "Active only",
                    isSelected: activeViewModel.showActiveOnly
                ) {
                    toggleActiveFilter()
                }
            }
            .padding(.vertical, 2)
        }
    }

    private var yourRoutinesSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("YOUR ROUTINES (\(filteredRoutines.count))")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            if filteredRoutines.isEmpty {
                emptyRoutinesCard
            } else {
                ForEach(filteredRoutines) { routine in
                    routineRowDestination(for: routine)
                }
            }
        }
    }

    private func routineRowDestination(for routine: RoutineTemplate) -> some View {
        RoutineCardView(
            routine: routine,
            viewModel: activeViewModel,
            onSelectRoutine: onSelectRoutine
        ) {
            activeViewModel.toggleActive(routine, in: modelContext)
        }
    }

    private var exploreTemplatesSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("EXPLORE TEMPLATES")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            if filteredBlueprints.isEmpty {
                Text("No matching templates for this filter.")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .padding(NebliiSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .nebliiCardStyle()
            } else {
                ForEach(filteredBlueprints) { blueprint in
                    RoutineBlueprintCardView(
                        blueprint: blueprint,
                        isAdopted: activeViewModel.isBlueprintAdopted(blueprint, in: allRoutines)
                    ) {
                        activeViewModel.adoptBlueprint(blueprint, in: modelContext)
                    }
                }
            }
        }
    }
}

private extension RoutinesLibraryView {
    func filterChip(
        title: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(NebliiTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? NebliiColor.periwinkleAccent : NebliiColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? NebliiColor.periwinkleAccent : NebliiColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    var emptyRoutinesCard: some View {
        VStack(spacing: NebliiSpacing.sm) {
            NebliiOrbMascotView(mood: .idle, size: 52)
            Text("No routines match yet")
                .font(NebliiTypography.editorialHeadline)
                .foregroundStyle(NebliiColor.primaryInk)
            Text("Create a custom sequence or add one of our gentle templates below.")
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .multilineTextAlignment(.center)
            NebliiSecondaryButton(title: "Create Custom Routine", leadingSystemImage: "plus") {
                activeViewModel.beginCreateRoutine()
            }
        }
        .padding(NebliiSpacing.lg)
        .frame(maxWidth: .infinity)
        .nebliiCardStyle()
    }

    func statusBanner(message: String) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(NebliiColor.periwinkleAccent)
                .accessibilityHidden(true)
            Text(message)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.primaryInk)
            Spacer()
            Button {
                activeViewModel.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss message")
        }
        .padding(.leading, NebliiSpacing.md)
        .padding(.trailing, NebliiSpacing.xxs)
        .background(NebliiColor.lavenderSurface, in: Capsule())
    }

    func updateSectionFilter(_ section: TimeOfDaySection?) {
        if reduceMotion {
            activeViewModel.selectedSectionFilter = section
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                activeViewModel.selectedSectionFilter = section
            }
        }
    }

    func toggleActiveFilter() {
        if reduceMotion {
            activeViewModel.showActiveOnly.toggle()
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                activeViewModel.showActiveOnly.toggle()
            }
        }
    }
}
