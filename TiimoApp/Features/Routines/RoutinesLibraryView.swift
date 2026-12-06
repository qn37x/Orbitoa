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
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                headerRow
                if let message = activeViewModel.statusMessage {
                    statusBanner(message: message)
                }
                searchBar
                sectionFilterRow
                yourRoutinesSection
                exploreTemplatesSection
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .sheet(isPresented: isEditorPresented) {
            RoutineEditorView(
                existingRoutine: activeViewModel.editingRoutine,
                viewModel: activeViewModel
            )
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: TiimoSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Routines")
                    .font(TiimoTypography.displayTitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                Text("Predictable anchors for calmer days")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }

            Spacer(minLength: TiimoSpacing.xs)

            Button {
                activeViewModel.beginCreateRoutine()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                    Text("New Routine")
                        .font(TiimoTypography.caption)
                        .fontWeight(.bold)
                }
                .foregroundStyle(TiimoColor.invertedInk)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 44)
                .background(TiimoColor.primaryInk, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New Routine")
            .accessibilityHint("Opens the custom routine builder")
        }
    }

    private var searchBar: some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(TiimoColor.tertiaryInk)
                .accessibilityHidden(true)

            TextField("Search routines or steps", text: searchQueryBinding)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.primaryInk)
                .accessibilityLabel("Search routines")

            if !activeViewModel.searchQuery.isEmpty {
                Button {
                    activeViewModel.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(TiimoColor.tertiaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, TiimoSpacing.sm)
        .padding(.trailing, TiimoSpacing.xxs)
        .frame(minHeight: 44)
        .tiimoCardStyle(cornerRadius: TiimoRadius.pill)
    }

    private var sectionFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: TiimoSpacing.xs) {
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
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("YOUR ROUTINES (\(filteredRoutines.count))")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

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
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("EXPLORE TEMPLATES")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            if filteredBlueprints.isEmpty {
                Text("No matching templates for this filter.")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .padding(TiimoSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .tiimoCardStyle()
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
                .font(TiimoTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? TiimoColor.periwinkleAccent : TiimoColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? TiimoColor.periwinkleAccent : TiimoColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    var emptyRoutinesCard: some View {
        VStack(spacing: TiimoSpacing.sm) {
            TiimoOrbMascotView(mood: .idle, size: 52)
            Text("No routines match yet")
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(TiimoColor.primaryInk)
            Text("Create a custom sequence or add one of our gentle templates below.")
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
                .multilineTextAlignment(.center)
            TiimoSecondaryButton(title: "Create Custom Routine", leadingSystemImage: "plus") {
                activeViewModel.beginCreateRoutine()
            }
        }
        .padding(TiimoSpacing.lg)
        .frame(maxWidth: .infinity)
        .tiimoCardStyle()
    }

    func statusBanner(message: String) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(TiimoColor.periwinkleAccent)
                .accessibilityHidden(true)
            Text(message)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.primaryInk)
            Spacer()
            Button {
                activeViewModel.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss message")
        }
        .padding(.leading, TiimoSpacing.md)
        .padding(.trailing, TiimoSpacing.xxs)
        .background(TiimoColor.lavenderSurface, in: Capsule())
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