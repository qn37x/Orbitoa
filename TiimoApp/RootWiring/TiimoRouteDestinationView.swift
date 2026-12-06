import SwiftData
import SwiftUI

/// Resolves every `AppRoute` destination into its production SwiftUI feature view.
public struct TiimoRouteDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \TiimoTask.sortOrder) private var tasks: [TiimoTask]
    @Query private var profiles: [UserProfile]

    @State private var todoViewModel = TodoInboxViewModel()

    public let route: AppRoute
    public let coordinator: TiimoRootCoordinator

    public init(route: AppRoute, coordinator: TiimoRootCoordinator) {
        self.route = route
        self.coordinator = coordinator
    }

    public var body: some View {
        switch route {
        case .taskDetail(let taskID):
            taskDetailDestination(for: taskID)
        case .routineDetail(let routineID):
            RoutineDetailView(routineID: routineID)
        case .lessonDetail(let lessonID):
            LearnArticleDetailView(lessonID: lessonID)
        case .calendarSettings:
            CalendarSettingsView()
        case .appSettings:
            appSettingsDestination
        case .paywall:
            PaywallView(
                onOpenLegal: { coordinator.router.push(.legalPrivacy) },
                onDismiss: { coordinator.router.pop() }
            )
        case .desktopCompanion:
            DesktopCompanionView()
        case .legalPrivacy:
            LegalPrivacyView()
        case .routinesLibrary:
            RoutinesLibraryView { routineID in
                coordinator.router.push(.routineDetail(routineID))
            }
        case .accountManagement:
            accountManagementDestination
        }
    }
}

private extension TiimoRouteDestinationView {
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
            VStack(spacing: TiimoSpacing.md) {
                TiimoOrbMascotView(mood: .thinking, size: 64)

                Text("Task unavailable")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text("This task may have been deleted or completed elsewhere.")
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .multilineTextAlignment(.center)

                TiimoSecondaryButton(title: "Back") {
                    coordinator.router.pop()
                }
            }
            .padding(TiimoSpacing.xl)
            .frame(maxWidth: .infinity)
            .tiimoCardStyle()
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .navigationTitle("Task Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    var appSettingsDestination: some View {
        AppSettingsView(
            onOpenAccount: { coordinator.router.push(.accountManagement) },
            onOpenCalendars: { coordinator.router.push(.calendarSettings) },
            onOpenPaywall: { coordinator.presentSheet(.paywall) },
            onOpenWidgets: { coordinator.openWidgetGuide() },
            onOpenDesktop: { coordinator.router.push(.desktopCompanion) },
            onOpenLegal: { coordinator.router.push(.legalPrivacy) },
            onReplayOnboarding: { coordinator.replayOnboarding() }
        )
    }

    var accountManagementDestination: some View {
        AuthAccountView(
            profile: profiles.first ?? UserProfile(),
            showGuestOption: false,
            onAccountDeleted: {
                coordinator.handleAccountDeleted(in: modelContext)
            }
        )
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
    }
}
