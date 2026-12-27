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
            VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                headerRow
                if let message = activeViewModel.statusMessage {
                    statusBanner(message: message)
                        .liviiAutoDismiss(id: message, after: .seconds(3.5)) {
                            activeViewModel.statusMessage = nil
                        }
                }
                searchBar
                sectionFilterRow
                yourRoutinesSection
                exploreTemplatesSection
            }
            .padding(LiviiSpacing.md)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
        .sheet(isPresented: isEditorPresented) {
            RoutineEditorView(
                existingRoutine: activeViewModel.editingRoutine,
                viewModel: activeViewModel
            )
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: LiviiSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Routines")
                    .font(LiviiTypography.displayTitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                Text("Predictable anchors for calmer days")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }

            Spacer(minLength: LiviiSpacing.xs)

            Button {
                activeViewModel.beginCreateRoutine()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                    Text("New Routine")
                        .font(LiviiTypography.caption)
                        .fontWeight(.bold)
                }
                .foregroundStyle(LiviiColor.invertedInk)
                .padding(.horizontal, LiviiSpacing.md)
                .frame(minHeight: 44)
                .background(LiviiColor.primaryInk, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New Routine")
            .accessibilityHint("Opens the custom routine builder")
        }
    }

    private var searchBar: some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(LiviiColor.tertiaryInk)
                .accessibilityHidden(true)

            TextField("Search routines or steps", text: searchQueryBinding)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .accessibilityLabel("Search routines")

            if !activeViewModel.searchQuery.isEmpty {
                Button {
                    activeViewModel.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(LiviiColor.tertiaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, LiviiSpacing.sm)
        .padding(.trailing, LiviiSpacing.xxs)
        .frame(minHeight: 44)
        .liviiCardStyle(cornerRadius: LiviiRadius.pill)
    }

    private var sectionFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LiviiSpacing.xs) {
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
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            Text("YOUR ROUTINES (\(filteredRoutines.count))")
                .font(LiviiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(LiviiColor.secondaryInk)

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
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            Text("EXPLORE TEMPLATES")
                .font(LiviiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(LiviiColor.secondaryInk)

            if filteredBlueprints.isEmpty {
                Text("No matching templates for this filter.")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .padding(LiviiSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .liviiCardStyle()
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
                .font(LiviiTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? LiviiColor.invertedInk : LiviiColor.primaryInk)
                .padding(.horizontal, LiviiSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? LiviiColor.periwinkleAccent : LiviiColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? LiviiColor.periwinkleAccent : LiviiColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    var emptyRoutinesCard: some View {
        VStack(spacing: LiviiSpacing.sm) {
            LiviiOrbMascotView(mood: .idle, size: 52)
            Text("No routines match yet")
                .font(LiviiTypography.editorialHeadline)
                .foregroundStyle(LiviiColor.primaryInk)
            Text("Create a custom sequence or add one of our gentle templates below.")
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.secondaryInk)
                .multilineTextAlignment(.center)
            LiviiSecondaryButton(title: "Create Custom Routine", leadingSystemImage: "plus") {
                activeViewModel.beginCreateRoutine()
            }
        }
        .padding(LiviiSpacing.lg)
        .frame(maxWidth: .infinity)
        .liviiCardStyle()
    }

    func statusBanner(message: String) -> some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(LiviiColor.periwinkleAccent)
                .accessibilityHidden(true)
            Text(message)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
            Spacer()
            Button {
                activeViewModel.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss message")
        }
        .padding(.leading, LiviiSpacing.md)
        .padding(.trailing, LiviiSpacing.xxs)
        .background(LiviiColor.lavenderSurface, in: Capsule())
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
