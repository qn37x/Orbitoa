import SwiftData
import SwiftUI

/// Resolves every `AppSheet` presentation into its production SwiftUI modal view.
public struct OrbitoaSheetDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OrbitoaTask.sortOrder) private var tasks: [OrbitoaTask]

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
}
