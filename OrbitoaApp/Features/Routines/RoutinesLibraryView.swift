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
            VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                headerRow
                if let message = activeViewModel.statusMessage {
                    statusBanner(message: message)
                }
                searchBar
                sectionFilterRow
                yourRoutinesSection
                exploreTemplatesSection
            }
            .padding(YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .sheet(isPresented: isEditorPresented) {
            RoutineEditorView(
                existingRoutine: activeViewModel.editingRoutine,
                viewModel: activeViewModel
            )
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: YolloaSpacing.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Routines")
                    .font(YolloaTypography.displayTitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                Text("Predictable anchors for calmer days")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            Spacer(minLength: YolloaSpacing.xs)

            Button {
                activeViewModel.beginCreateRoutine()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus")
                        .font(.caption.weight(.bold))
                        .accessibilityHidden(true)
                    Text("New Routine")
                        .font(YolloaTypography.caption)
                        .fontWeight(.bold)
                }
                .foregroundStyle(YolloaColor.invertedInk)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 44)
                .background(YolloaColor.primaryInk, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("New Routine")
            .accessibilityHint("Opens the custom routine builder")
        }
    }

    private var searchBar: some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: "magnifyingglass")
                .font(.subheadline)
                .foregroundStyle(YolloaColor.tertiaryInk)
                .accessibilityHidden(true)

            TextField("Search routines or steps", text: searchQueryBinding)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .accessibilityLabel("Search routines")

            if !activeViewModel.searchQuery.isEmpty {
                Button {
                    activeViewModel.searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.subheadline)
                        .foregroundStyle(YolloaColor.tertiaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, YolloaSpacing.sm)
        .padding(.trailing, YolloaSpacing.xxs)
        .frame(minHeight: 44)
        .yolloaCardStyle(cornerRadius: YolloaRadius.pill)
    }

    private var sectionFilterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: YolloaSpacing.xs) {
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("YOUR ROUTINES (\(filteredRoutines.count))")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("EXPLORE TEMPLATES")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            if filteredBlueprints.isEmpty {
                Text("No matching templates for this filter.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .padding(YolloaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .yolloaCardStyle()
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
                .font(YolloaTypography.caption)
                .fontWeight(isSelected ? .bold : .medium)
                .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 44)
                .background(
                    isSelected ? YolloaColor.periwinkleAccent : YolloaColor.elevatedSurface,
                    in: Capsule()
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? YolloaColor.periwinkleAccent : YolloaColor.divider,
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    var emptyRoutinesCard: some View {
        VStack(spacing: YolloaSpacing.sm) {
            YolloaOrbMascotView(mood: .idle, size: 52)
            Text("No routines match yet")
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(YolloaColor.primaryInk)
            Text("Create a custom sequence or add one of our gentle templates below.")
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .multilineTextAlignment(.center)
            YolloaSecondaryButton(title: "Create Custom Routine", leadingSystemImage: "plus") {
                activeViewModel.beginCreateRoutine()
            }
        }
        .padding(YolloaSpacing.lg)
        .frame(maxWidth: .infinity)
        .yolloaCardStyle()
    }

    func statusBanner(message: String) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(YolloaColor.periwinkleAccent)
                .accessibilityHidden(true)
            Text(message)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.primaryInk)
            Spacer()
            Button {
                activeViewModel.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss message")
        }
        .padding(.leading, YolloaSpacing.md)
        .padding(.trailing, YolloaSpacing.xxs)
        .background(YolloaColor.lavenderSurface, in: Capsule())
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
