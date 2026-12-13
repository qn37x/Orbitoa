import SwiftData
import SwiftUI

/// Resolves every `AppRoute` destination into its production SwiftUI feature view.
public struct YolloaRouteDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \YolloaTask.sortOrder) private var tasks: [YolloaTask]
    @Query private var profiles: [UserProfile]

    @State private var todoViewModel = TodoInboxViewModel()

    public let route: AppRoute
    public let coordinator: YolloaRootCoordinator

    public init(route: AppRoute, coordinator: YolloaRootCoordinator) {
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

private extension YolloaRouteDestinationView {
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
            VStack(spacing: YolloaSpacing.md) {
                YolloaOrbMascotView(mood: .thinking, size: 64)

                Text("Task unavailable")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text("This task may have been deleted or completed elsewhere.")
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .multilineTextAlignment(.center)

                YolloaSecondaryButton(title: "Back") {
                    coordinator.router.pop()
                }
            }
            .padding(YolloaSpacing.xl)
            .frame(maxWidth: .infinity)
            .yolloaCardStyle()
            .padding(YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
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
