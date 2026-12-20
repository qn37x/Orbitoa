import SwiftData
import SwiftUI

/// Resolves every `AppRoute` destination into its production SwiftUI feature view.
public struct OrbitoaRouteDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \OrbitoaTask.sortOrder) private var tasks: [OrbitoaTask]
    @Query private var profiles: [UserProfile]

    @State private var todoViewModel = TodoInboxViewModel()

    public let route: AppRoute
    public let coordinator: OrbitoaRootCoordinator

    public init(route: AppRoute, coordinator: OrbitoaRootCoordinator) {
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
        case .desktopCompanion:
            DesktopCompanionView()
        case .legalPrivacy:
            LegalPrivacyView()
        case .legalDocument(let kind):
            LegalPrivacyView(initialKind: kind)
        case .routinesLibrary:
            RoutinesLibraryView { routineID in
                coordinator.router.push(.routineDetail(routineID))
            }
        case .accountManagement:
            accountManagementDestination
        }
    }
}

private extension OrbitoaRouteDestinationView {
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
            VStack(spacing: OrbitoaSpacing.md) {
                OrbitoaOrbMascotView(mood: .thinking, size: 64)

                Text("Task unavailable")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("This task may have been deleted or completed elsewhere.")
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .multilineTextAlignment(.center)

                OrbitoaSecondaryButton(title: "Back") {
                    coordinator.router.pop()
                }
            }
            .padding(OrbitoaSpacing.xl)
            .frame(maxWidth: .infinity)
            .orbitoaCardStyle()
            .padding(OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle("Task Details")
        .navigationBarTitleDisplayMode(.inline)
    }

    var appSettingsDestination: some View {
        AppSettingsView(
            onOpenAccount: { coordinator.router.push(.accountManagement) },
            onOpenCalendars: { coordinator.router.push(.calendarSettings) },
            onOpenWidgets: { coordinator.openWidgetGuide() },
            onOpenDesktop: { coordinator.router.push(.desktopCompanion) },
            onOpenLegal: { coordinator.router.push(.legalPrivacy) },
            onOpenLegalDocument: { kind in
                coordinator.router.push(.legalDocument(kind))
            },
            onReplayOnboarding: { coordinator.replayOnboarding() },
            onDeleteAccount: {
                coordinator.handleAccountDeleted(in: modelContext)
            }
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
