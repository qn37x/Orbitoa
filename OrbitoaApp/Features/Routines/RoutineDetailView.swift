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
        .background(YolloaColor.canvas.ignoresSafeArea())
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
        VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
            if let message = activeViewModel.statusMessage {
                statusBanner(message: message)
            }
            heroCard(for: routine)
            cadenceCard(for: routine)
            timelineSection(for: routine)
            actionsSection(for: routine)
        }
        .padding(YolloaSpacing.md)
    }
}

private extension RoutineDetailView {
    func heroCard(for routine: RoutineTemplate) -> some View {
        let total = RoutinesCatalogEngine.formatDuration(max(1, routine.totalDurationMinutes))
        let stepCount = routine.steps.count

        return VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack(spacing: YolloaSpacing.md) {
                YolloaIconBadge(icon: routine.emoji, color: routine.badgeColor, size: 60)

                VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                    Text(routine.section.displayTitle)
                        .font(YolloaTypography.sectionPill)
                        .tracking(0.8)
                        .foregroundStyle(YolloaColor.periwinkleAccent)

                    Text(routine.title)
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text("\(stepCount) \(stepCount == 1 ? "step" : "steps") · \(total)")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }

                Spacer()
            }

            if !routine.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(routine.summary)
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }

            HStack {
                Text(routine.isActive ? "Active in schedule" : "Paused")
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(routine.isActive ? YolloaColor.success : YolloaColor.secondaryInk)
                Spacer()
                Button {
                    activeViewModel.toggleActive(routine, in: modelContext)
                } label: {
                    Text(routine.isActive ? "Pause" : "Activate")
                        .font(YolloaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(YolloaColor.primaryInk)
                        .padding(.horizontal, YolloaSpacing.md)
                        .frame(minHeight: 44)
                        .background(YolloaColor.lavenderSurface, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func cadenceCard(for routine: RoutineTemplate) -> some View {
        let activeDays = Set(RoutinesCatalogEngine.sanitizeWeekdays(routine.weekdays))
        return VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack {
                Text("CADENCE")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)
                Spacer()
                Text(RoutinesCatalogEngine.formatWeekdays(routine.weekdays))
                    .font(YolloaTypography.caption)
                    .fontWeight(.semibold)
                    .foregroundStyle(YolloaColor.primaryInk)
            }

            HStack(spacing: YolloaSpacing.xs) {
                ForEach(1...7, id: \.self) { weekday in
                    let isSelected = activeDays.contains(weekday)
                    let shortName = RoutinesCatalogEngine.weekdayShortName(for: weekday) ?? ""
                    Text(RoutinesCatalogEngine.weekdayLetter(for: weekday))
                        .font(YolloaTypography.caption)
                        .fontWeight(.bold)
                        .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.tertiaryInk)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(
                            isSelected ? YolloaColor.periwinkleAccent : YolloaColor.canvas,
                            in: Circle()
                        )
                        .accessibilityLabel(shortName)
                        .accessibilityValue(isSelected ? "Active" : "Inactive")
                }
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func timelineSection(for routine: RoutineTemplate) -> some View {
        let scheduled = RoutinesCatalogEngine.scheduledSteps(for: routine, on: Date())
        let steps = RoutinesCatalogEngine.orderedSteps(from: routine)

        return VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("ORDERED STEPS")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            if steps.isEmpty {
                Text("No steps added yet. Tap Customize Routine to add steps.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .padding(YolloaSpacing.md)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .yolloaCardStyle()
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
        VStack(spacing: YolloaSpacing.sm) {
            YolloaPrimaryButton(
                title: "Add to Today",
                trailingSystemImage: "calendar.badge.plus"
            ) {
                activeViewModel.scheduleRoutineForDay(routine, on: Date(), in: modelContext)
            }

            YolloaSecondaryButton(
                title: "Mark Routine Complete",
                leadingSystemImage: "checkmark.circle"
            ) {
                activeViewModel.completeRoutineRun(routine, in: modelContext)
            }

            YolloaSecondaryButton(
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
                        .font(YolloaTypography.ctaLabel)
                        .foregroundStyle(YolloaColor.destructive)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Delete custom routine")
            }
        }
        .padding(.top, YolloaSpacing.xs)
    }

    private func statusBanner(message: String) -> some View {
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

    private var missingRoutineView: some View {
        VStack(spacing: YolloaSpacing.md) {
            YolloaOrbMascotView(mood: .thinking, size: 64)
            Text("Routine not found")
                .font(YolloaTypography.editorialHeadline)
                .foregroundStyle(YolloaColor.primaryInk)
            Text("This routine may have been removed. Return to the Routines Library to explore templates.")
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(YolloaSpacing.xl)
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
