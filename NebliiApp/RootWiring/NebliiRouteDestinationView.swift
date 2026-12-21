import SwiftData
import SwiftUI

/// Resolves every `AppRoute` destination into its production SwiftUI feature view.
public struct NebliiRouteDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \NebliiTask.sortOrder) private var tasks: [NebliiTask]
    @Query private var profiles: [UserProfile]

    @State private var todoViewModel = TodoInboxViewModel()

    public let route: AppRoute
    public let coordinator: NebliiRootCoordinator

    public init(route: AppRoute, coordinator: NebliiRootCoordinator) {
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

private extension NebliiRouteDestinationView {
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
            VStack(spacing: NebliiSpacing.md) {
                NebliiOrbMascotView(mood: .thinking, size: 64)

                Text("Task unavailable")
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text("This task may have been deleted or completed elsewhere.")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .multilineTextAlignment(.center)

                NebliiSecondaryButton(title: "Back") {
                    coordinator.router.pop()
                }
            }
            .padding(NebliiSpacing.xl)
            .frame(maxWidth: .infinity)
            .nebliiCardStyle()
            .padding(NebliiSpacing.md)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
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
