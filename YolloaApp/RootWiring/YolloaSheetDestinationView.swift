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
            AICompanionView(
                selectedTab: coordinator.router.selectedTab,
                onSelectTab: { tab in
                    coordinator.router.selectedTab = tab
                    coordinator.router.dismissSheet()
                },
                onDismiss: {
                    coordinator.router.dismissSheet()
                }
            )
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
        let editingTask = editingTaskID.flatMap { id in
            tasks.first(where: { $0.id == id })
        }
        return TaskComposerSheet(
            editingTask: editingTask,
            onSaved: { _ in
                coordinator.syncWidgetTasks(from: tasks)
            },
            onDismiss: {
                coordinator.router.dismissSheet()
            }
        )
    }

    @ViewBuilder
    func trophyDetailDestination(for trophyID: String) -> some View {
        let allItems = ProgressAnalyticsEngine.buildTrophyDisplayItems(
            tasks: tasks,
            sessions: sessions,
            reflections: reflections,
            records: trophies
        )
        let selectedItem = allItems.first(where: { $0.id == trophyID }) ?? allItems.first
        if let selectedItem {
            NavigationStack {
                VStack(spacing: YolloaSpacing.lg) {
                    YolloaIconBadge(
                        icon: selectedItem.emoji,
                        color: selectedItem.badgeColor,
                        size: 72
                    )

                    Text(selectedItem.title)
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text(selectedItem.description)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                        .multilineTextAlignment(.center)

                    YolloaProgressTrack(progress: selectedItem.progressFraction)
                        .padding(.horizontal, YolloaSpacing.xl)

                    Text("\(selectedItem.progressCount) / \(selectedItem.targetCount)")
                        .font(YolloaTypography.caption.monospacedDigit())
                        .foregroundStyle(YolloaColor.secondaryInk)

                    YolloaPrimaryButton(title: "Done") {
                        coordinator.router.dismissSheet()
                    }
                    .padding(.horizontal, YolloaSpacing.lg)
                }
                .padding(YolloaSpacing.xl)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(YolloaColor.canvas.ignoresSafeArea())
                .navigationTitle("Collectible")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") {
                            coordinator.router.dismissSheet()
                        }
                    }
                }
            }
        } else {
            EmptyView()
        }
    }
}
