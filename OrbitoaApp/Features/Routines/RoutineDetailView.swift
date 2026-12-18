import SwiftData
import SwiftUI

/// Detailed routine overview with weekday cadence, ordered step timeline, and Today/completion actions.
public struct RoutineDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query private var allRoutines: [RoutineTemplate]
    @Query private var profiles: [UserProfile]

    @State private var fallbackViewModel = RoutinesViewModel()
    @State private var isShowingEditor = false
    @State private var isConfirmingDelete = false
    @State private var didDeleteRoutine = false

    private let directRoutine: RoutineTemplate?
    private let routineID: UUID
    private let injectedViewModel: RoutinesViewModel?

    public init(routine: RoutineTemplate, viewModel: RoutinesViewModel? = nil) {
        self.directRoutine = routine
        self.routineID = routine.id
        self.injectedViewModel = viewModel
    }

    public init(routineID: UUID, viewModel: RoutinesViewModel? = nil) {
        self.directRoutine = nil
        self.routineID = routineID
        self.injectedViewModel = viewModel
    }

    private var activeViewModel: RoutinesViewModel {
        injectedViewModel ?? fallbackViewModel
    }

    private var resolvedRoutine: RoutineTemplate? {
        guard !didDeleteRoutine else {
            return nil
        }
        if let liveMatch = allRoutines.first(where: { $0.id == routineID }) {
            return liveMatch
        }
        if let directRoutine, !directRoutine.isDeleted {
            return directRoutine
        }
        return nil
    }

    private var use24Hour: Bool {
        profiles.first?.use24HourClock ?? false
    }

    public var body: some View {
        ScrollView {
            if let routine = resolvedRoutine {
                detailContent(for: routine)
            } else {
                missingRoutineView
            }
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle(resolvedRoutine?.title ?? "Routine Details")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isShowingEditor) {
            if let routine = resolvedRoutine {
                RoutineEditorView(existingRoutine: routine, viewModel: activeViewModel)
            }
        }
        .confirmationDialog(
            "Delete Routine?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            if let routine = resolvedRoutine, !routine.isBuiltIn {
                Button("Delete Routine", role: .destructive) {
                    didDeleteRoutine = true
                    activeViewModel.deleteRoutine(routine, in: modelContext)
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the custom routine and its steps from your library.")
        }
    }

    private func detailContent(for routine: RoutineTemplate) -> some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
            if let message = activeViewModel.statusMessage {
                statusBanner(message: message)
                    .orbitoaAutoDismiss(id: message, after: .seconds(3.5)) {
                        activeViewModel.statusMessage = nil
                    }
            }
            heroCard(for: routine)
            cadenceCard(for: routine)
            timelineSection(for: routine)
            actionsSection(for: routine)
        }
        .padding(OrbitoaSpacing.md)
    }
}

private extension RoutineDetailView {
    func heroCard(for routine: RoutineTemplate) -> some View {
        let total = RoutinesCatalogEngine.formatDuration(max(1, routine.totalDurationMinutes))
        let stepCount = routine.steps.count

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack(spacing: OrbitoaSpacing.md) {
                OrbitoaIconBadge(icon: routine.emoji, color: routine.badgeColor, size: 60)

                VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                    Text(routine.section.displayTitle)
                        .font(OrbitoaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(OrbitoaColor.periwinkleAccent)

                    Text(routine.title)
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("\(stepCount) \(stepCount == 1 ? "step" : "steps") · \(total)")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }

                Spacer()
            }

            if !routine.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(routine.summary)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }

            HStack {
                Text(routine.isActive ? "Active in schedule" : "Paused")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(routine.isActive ? OrbitoaColor.success : OrbitoaColor.secondaryInk)
                Spacer()
                Button {
                    activeViewModel.toggleActive(routine, in: modelContext)
                } label: {
                    Text(routine.isActive ? "Pause" : "Activate")
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .padding(.horizontal, OrbitoaSpacing.md)
                        .frame(minHeight: 44)
                        .background(OrbitoaColor.lavenderSurface, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func cadenceCard(for routine: RoutineTemplate) -> some View {
        let activeDays = Set(RoutinesCatalogEngine.sanitizeWeekdays(routine.weekdays))
        return VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack {
                Text("CADENCE")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                Spacer()
                Text(RoutinesCatalogEngine.formatWeekdays(routine.weekdays))
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }

            HStack(spacing: OrbitoaSpacing.xs) {
                ForEach(1...7, id: \.self) { weekday in
                    let isSelected = activeDays.contains(weekday)
                    let shortName = RoutinesCatalogEngine.weekdayShortName(for: weekday) ?? ""
                    Text(RoutinesCatalogEngine.weekdayLetter(for: weekday))
                        .font(OrbitoaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.tertiaryInk)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(
                            isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.canvas,
                            in: Circle()
                        )
                        .accessibilityLabel(shortName)
                        .accessibilityValue(isSelected ? "Active" : "Inactive")
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func timelineSection(for routine: RoutineTemplate) -> some View {
        let scheduled = RoutinesCatalogEngine.scheduledSteps(for: routine, on: Date())
        let steps = RoutinesCatalogEngine.orderedSteps(from: routine)

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("ORDERED STEPS")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            if steps.isEmpty {
                Text("No steps added yet. Tap Customize Routine to add steps.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .padding(OrbitoaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .orbitoaCardStyle()
            } else {
                ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                    let rangeText: String? = scheduled.indices.contains(index)
                        ? TodayReshuffleEngine.formatTimeRange(
                            startTime: scheduled[index].startTime,
                            durationMinutes: scheduled[index].durationMinutes,
                            use24Hour: use24Hour
                        )
                        : nil

                    RoutineStepRowView(
                        stepNumber: index + 1,
                        emoji: step.emoji,
                        title: step.title,
                        durationMinutes: step.durationMinutes,
                        badgeColor: routine.badgeColor,
                        scheduledTimeRange: rangeText,
                        isLast: index == steps.count - 1
                    )
                }
            }
        }
    }

    private func actionsSection(for routine: RoutineTemplate) -> some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaPrimaryButton(
                title: "Add to Today",
                trailingSystemImage: "calendar.badge.plus"
            ) {
                activeViewModel.scheduleRoutineForDay(routine, on: Date(), in: modelContext)
            }

            OrbitoaSecondaryButton(
                title: "Mark Routine Complete",
                leadingSystemImage: "checkmark.circle"
            ) {
                activeViewModel.completeRoutineRun(routine, in: modelContext)
            }

            OrbitoaSecondaryButton(
                title: "Customize Routine",
                leadingSystemImage: "slider.horizontal.3"
            ) {
                activeViewModel.errorMessage = nil
                isShowingEditor = true
            }

            if !routine.isBuiltIn {
                Button(role: .destructive) {
                    isConfirmingDelete = true
                } label: {
                    Text("Delete Custom Routine")
                        .font(OrbitoaTypography.ctaLabel)
                        .foregroundStyle(OrbitoaColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete custom routine")
            }
        }
        .padding(.top, OrbitoaSpacing.xs)
    }

    private func statusBanner(message: String) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "sparkles")
                .font(.caption.weight(.bold))
                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                .accessibilityHidden(true)
            Text(message)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.primaryInk)
            Spacer()
            Button {
                activeViewModel.statusMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss message")
        }
        .padding(.leading, OrbitoaSpacing.md)
        .padding(.trailing, OrbitoaSpacing.xxs)
        .background(OrbitoaColor.lavenderSurface, in: Capsule())
    }

    private var missingRoutineView: some View {
        VStack(spacing: OrbitoaSpacing.md) {
            OrbitoaOrbMascotView(mood: .thinking, size: 64)
            Text("Routine not found")
                .font(OrbitoaTypography.editorialHeadline)
                .foregroundStyle(OrbitoaColor.primaryInk)
            Text("This routine may have been removed. Return to the Routines Library to explore templates.")
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(OrbitoaSpacing.xl)
        .frame(maxWidth: .infinity)
    }
}

/// Convenience wrapper for routing directly to `RoutineDetailView` by UUID.
public struct RoutineDetailByIDView: View {
    public let routineID: UUID
    private let viewModel: RoutinesViewModel?

    public init(routineID: UUID, viewModel: RoutinesViewModel? = nil) {
        self.routineID = routineID
        self.viewModel = viewModel
    }

    public var body: some View {
        RoutineDetailView(routineID: routineID, viewModel: viewModel)
    }
}
