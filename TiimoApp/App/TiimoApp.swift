import SwiftUI

@main
struct TiimoApp: App {
    @State private var router = AppRouter()

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $router.navigationPath) {
                TiimoTabShellView(
                    router: router,
                    showProBanner: true,
                    onTapPro: { router.present(.paywall) },
                    onTapAICompanion: { router.present(.aiCompanion) },
                    todo: {
                        SkeletonTabSurface(
                            tab: .todo,
                            headline: "Your To-do Space",
                            subtitle: "Capture tasks and organize anytime priorities.",
                            badgeIcon: "checklist",
                            badgeColor: .lavender
                        ) {
                            router.present(.taskComposer(editingTaskID: nil))
                        }
                    },
                    today: {
                        SkeletonTodaySurface(
                            onAddTask: { router.present(.taskComposer(editingTaskID: nil)) },
                            onOpenSettings: { router.push(.appSettings) }
                        )
                    },
                    focus: {
                        SkeletonTabSurface(
                            tab: .focus,
                            headline: "Deep Focus",
                            subtitle: "Gentle visual timers designed for calm momentum.",
                            badgeIcon: "timer",
                            badgeColor: .sky
                        ) {
                            router.present(.moodCheckIn)
                        }
                    },
                    progress: {
                        SkeletonTabSurface(
                            tab: .progress,
                            headline: "Steady Progress",
                            subtitle: "Celebrate completed moments without streak pressure.",
                            badgeIcon: "sparkles",
                            badgeColor: .mint
                        ) {
                            router.push(.routinesLibrary)
                        }
                    }
                )
                .navigationDestination(for: AppRoute.self) { route in
                    SkeletonRouteDestinationView(route: route)
                }
                .sheet(item: $router.activeSheet) { sheet in
                    SkeletonSheetView(sheet: sheet) {
                        router.dismissSheet()
                    }
                }
            }
            .onOpenURL { url in
                router.handleDeepLink(url)
            }
        }
    }
}

private struct SkeletonTodaySurface: View {
    @State private var isAnytimeExpanded = true
    @State private var didSlideComplete = false

    let onAddTask: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                        Text("Today")
                            .font(TiimoTypography.displayTitle)
                            .foregroundStyle(TiimoColor.primaryInk)

                        Text("Calm structure for the day ahead")
                            .font(TiimoTypography.cardSubtitle)
                            .foregroundStyle(TiimoColor.secondaryInk)
                    }

                    Spacer()

                    Button(action: onOpenSettings) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(TiimoColor.primaryInk)
                            .frame(width: 44, height: 44)
                            .background(TiimoColor.elevatedSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Settings")
                }

                TiimoProgressTrack(progress: didSlideComplete ? 1.0 : 0.45)

                TiimoSectionPillHeader(
                    title: "Anytime",
                    count: 1,
                    systemImage: "sparkles",
                    isExpanded: isAnytimeExpanded
                ) {
                    isAnytimeExpanded.toggle()
                }

                if isAnytimeExpanded {
                    HStack(spacing: TiimoSpacing.md) {
                        TiimoIconBadge(icon: "☀️", color: .butter, size: 44)
                        VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                            Text("Morning reset")
                                .font(TiimoTypography.cardTitle)
                                .foregroundStyle(TiimoColor.primaryInk)
                            Text("15 min • Gentle start")
                                .font(TiimoTypography.cardSubtitle)
                                .foregroundStyle(TiimoColor.secondaryInk)
                        }
                        Spacer()
                    }
                    .padding(TiimoSpacing.md)
                    .tiimoCardStyle()
                }

                SlideToUnlockBar(
                    title: didSlideComplete ? "Morning reset complete" : "Slide to complete reset"
                ) {
                    didSlideComplete = true
                }

                TiimoPrimaryButton(title: "Plan a new task", action: onAddTask)
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas)
    }
}

private struct SkeletonTabSurface: View {
    let tab: AppTab
    let headline: String
    let subtitle: String
    let badgeIcon: String
    let badgeColor: TiimoBadgeColor
    let action: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                HStack(spacing: TiimoSpacing.md) {
                    TiimoIconBadge(icon: badgeIcon, isSystemImage: true, color: badgeColor, size: 48)
                    VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                        Text(headline)
                            .font(TiimoTypography.editorialHeadline)
                            .foregroundStyle(TiimoColor.primaryInk)
                        Text(subtitle)
                            .font(TiimoTypography.cardSubtitle)
                            .foregroundStyle(TiimoColor.secondaryInk)
                    }
                }
                .padding(TiimoSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tiimoCardStyle()

                TiimoPrimaryButton(title: "Open \(tab.title) action", action: action)
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas)
    }
}

private struct SkeletonRouteDestinationView: View {
    let route: AppRoute

    var body: some View {
        VStack(spacing: TiimoSpacing.md) {
            TiimoOrbMascotView(mood: .happy, size: 64)
            Text(routeTitle)
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(TiimoColor.primaryInk)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(TiimoColor.canvas)
        .navigationTitle(routeTitle)
    }

    private var routeTitle: String {
        switch route {
        case .taskDetail:
            return "Task Details"
        case .routineDetail:
            return "Routine Details"
        case .lessonDetail:
            return "Lesson"
        case .calendarSettings:
            return "Calendar Sync"
        case .appSettings:
            return "Settings"
        case .paywall:
            return "Tiimo Pro"
        case .desktopCompanion:
            return "Desktop Companion"
        case .legalPrivacy:
            return "Privacy & Legal"
        case .routinesLibrary:
            return "Routines Library"
        case .accountManagement:
            return "Account"
        }
    }
}

private struct SkeletonSheetView: View {
    let sheet: AppSheet
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: TiimoSpacing.lg) {
            TiimoOrbMascotView(mood: sheet == .aiCompanion ? .waving : .happy, size: 72)

            Text(sheetTitle)
                .font(TiimoTypography.editorialHeadline)
                .foregroundStyle(sheet == .aiCompanion ? Color.white : TiimoColor.primaryInk)

            TiimoSecondaryButton(title: "Close", action: onDismiss)
        }
        .padding(TiimoSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(sheet == .aiCompanion ? TiimoColor.aiCanvas : TiimoColor.canvas)
    }

    private var sheetTitle: String {
        switch sheet {
        case .taskComposer:
            return "New Task"
        case .aiCompanion:
            return "Tiimo AI Companion"
        case .moodCheckIn:
            return "How are you feeling?"
        case .paywall:
            return "Tiimo Pro"
        case .trophyDetail:
            return "Milestone Trophy"
        }
    }
}
