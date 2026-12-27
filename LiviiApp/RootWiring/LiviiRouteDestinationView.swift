import SwiftData
import SwiftUI

/// Resolves every `AppRoute` destination into its production SwiftUI feature view.
public struct LiviiRouteDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \LiviiTask.sortOrder) private var tasks: [LiviiTask]
    @Query private var profiles: [UserProfile]

    @State private var todoViewModel = TodoInboxViewModel()

    public let route: AppRoute
    public let coordinator: LiviiRootCoordinator

    public init(route: AppRoute, coordinator: LiviiRootCoordinator) {
        self.route = route
        self.coordinator = coordinator
    }

    public var body: some View {
        switch route {
        case .taskDetail(let taskID):
            taskDetailDestination(for: taskID)
        case .routineDetail(let routineID):
            RoutineDetailView(routineID: routineID)
        case .calendarSettings:
            CalendarSettingsView()
        case .appSettings:
            appSettingsDestination
        case .legalPrivacy:
            LegalPrivacyView()
        case .legalDocument(let kind):
            LegalPrivacyView(initialKind: kind)
        case .routinesLibrary:
            RoutinesLibraryView { routineID in
                coordinator.router.push(.routineDetail(routineID))
            }
        }
    }
}

private extension LiviiRouteDestinationView {
    @ViewBuilder
    func taskDetailDestination(for taskID: UUID) -> some View {
        if let task = tasks.first(where: { $0.id == taskID }) {
            TodoTaskDetailView(
                task: task,
                viewModel: todoViewModel,
                onStartFocus: { focusedTask in
                    coordinator.startFocus(for: focusedTask)
                },
                onDeleted: {
                    coordinator.router.pop()
                }
            )
        } else {
            unavailableTaskView
        }
    }

    var unavailableTaskView: some View {
        ScrollView {
            VStack(spacing: LiviiSpacing.md) {
                LiviiOrbMascotView(mood: .thinking, size: 64)

                Text("Task unavailable")
                    .font(LiviiTypography.editorialHeadline)
                    .foregroundStyle(LiviiColor.primaryInk)

                Text("This task may have been deleted or completed elsewhere.")
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .multilineTextAlignment(.center)

                LiviiSecondaryButton(title: "Back") {
                    coordinator.router.pop()
                }
            }
            .padding(LiviiSpacing.xl)
            .frame(maxWidth: .infinity)
            .liviiCardStyle()
            .padding(LiviiSpacing.md)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
        .navigationTitle("Task Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    var appSettingsDestination: some View {
        AppSettingsView(
            onOpenCalendars: { coordinator.router.push(.calendarSettings) },
            onOpenWidgets: { coordinator.openWidgetGuide() },
            onOpenLegal: { coordinator.router.push(.legalPrivacy) },
            onOpenLegalDocument: { kind in
                coordinator.router.push(.legalDocument(kind))
            },
            onReplayOnboarding: { coordinator.replayOnboarding() }
        )
    }
}
