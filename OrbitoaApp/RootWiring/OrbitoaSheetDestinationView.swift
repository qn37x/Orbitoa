import SwiftData
import SwiftUI

/// Resolves every `AppSheet` presentation into its production SwiftUI modal view.
public struct OrbitoaSheetDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OrbitoaTask.sortOrder) private var tasks: [OrbitoaTask]
    @Query(sort: \FocusSessionRecord.startedAt, order: .reverse) private var sessions: [FocusSessionRecord]
    @Query(sort: \MoodReflection.createdAt, order: .reverse) private var reflections: [MoodReflection]
    @Query private var trophies: [TrophyRecord]

    public let sheet: AppSheet
    public let coordinator: OrbitoaRootCoordinator

    public init(sheet: AppSheet, coordinator: OrbitoaRootCoordinator) {
        self.sheet = sheet
        self.coordinator = coordinator
    }

    public var body: some View {
        switch sheet {
        case .taskComposer(let editingTaskID):
            taskComposerDestination(editingTaskID: editingTaskID)
        case .aiCompanion:
            AICompanionView {
                coordinator.router.dismissSheet()
            }
        case .moodCheckIn:
            ProgressMoodSheetView(
                onSave: { mood, energyLevel, note in
                    coordinator.recordMoodCheckIn(
                        mood: mood,
                        energyLevel: energyLevel,
                        note: note,
                        in: modelContext
                    )
                    coordinator.router.dismissSheet()
                },
                onCancel: {
                    coordinator.router.dismissSheet()
                }
            )
        case .paywall:
            PaywallView(
                onOpenLegal: {
                    coordinator.router.dismissSheet()
                    coordinator.router.push(.legalPrivacy)
                },
                onDismiss: {
                    coordinator.router.dismissSheet()
                }
            )
        case .trophyDetail(let trophyID):
            trophyDetailDestination(for: trophyID)
        }
    }
}

private extension OrbitoaSheetDestinationView {
    func taskComposerDestination(editingTaskID: UUID?) -> some View {
        let taskToEdit = editingTaskID.flatMap { targetID in
            tasks.first(where: { $0.id == targetID })
        }
        return TaskComposerView(editingTask: taskToEdit) { savedTask in
            var snapshotSource = tasks
            if !snapshotSource.contains(where: { $0.id == savedTask.id }) {
                snapshotSource.append(savedTask)
            }
            coordinator.syncWidgetTasks(from: snapshotSource)
            coordinator.router.dismissSheet()
        }
    }

    @ViewBuilder
    func trophyDetailDestination(for trophyID: UUID) -> some View {
        if let trophy = trophies.first(where: { $0.id == trophyID }) {
            let progressVM = ProgressViewModel()
            let isReady = progressVM.isTrophyUnlockReady(
                trophy,
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            )
            let effectiveCount = progressVM.effectiveProgressCount(
                for: trophy,
                tasks: tasks,
                sessions: sessions,
                reflections: reflections
            )
            ProgressTrophyUnlockSheet(
                trophy: trophy,
                isUnlockReady: isReady,
                effectiveProgressCount: effectiveCount,
                onUnlock: {
                    coordinator.unlockTrophy(trophy, in: modelContext)
                },
                onDismiss: {
                    coordinator.router.dismissSheet()
                }
            )
        } else {
            missingTrophyView
        }
    }

    var missingTrophyView: some View {
        NavigationStack {
            VStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: .thinking, size: 64)

                Text("Trophy unavailable")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("This milestone record could not be found.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .multilineTextAlignment(.center)

                OrbitoaSecondaryButton(title: "Close") {
                    coordinator.router.dismissSheet()
                }
            }
            .padding(OrbitoaSpacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(OrbitoaColor.canvas.ignoresSafeArea())
        }
    }
}
