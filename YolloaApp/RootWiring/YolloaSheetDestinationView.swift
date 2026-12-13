import SwiftData
import SwiftUI

/// Resolves every `AppSheet` presentation into its production SwiftUI modal view.
public struct YolloaSheetDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \YolloaTask.sortOrder) private var tasks: [YolloaTask]
    @Query(sort: \FocusSessionRecord.startedAt, order: .reverse) private var sessions: [FocusSessionRecord]
    @Query(sort: \MoodReflection.createdAt, order: .reverse) private var reflections: [MoodReflection]
    @Query private var trophies: [TrophyRecord]

    public let sheet: AppSheet
    public let coordinator: YolloaRootCoordinator

    public init(sheet: AppSheet, coordinator: YolloaRootCoordinator) {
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

private extension YolloaSheetDestinationView {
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
            VStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(mood: .thinking, size: 64)

                Text("Trophy unavailable")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text("This milestone record could not be found.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .multilineTextAlignment(.center)

                YolloaSecondaryButton(title: "Close") {
                    coordinator.router.dismissSheet()
                }
            }
            .padding(YolloaSpacing.xl)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(YolloaColor.canvas.ignoresSafeArea())
        }
    }
}
