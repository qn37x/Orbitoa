import Foundation
import Observation
import SwiftData
import SwiftUI

/// Extended deep-link targets resolved by `NebliiRootDeepLinkResolver`.
public enum NebliiRootDeepLinkAction: Equatable, Sendable {
    case core(NebliiDeepLink)
    case widgetGuide
    case onboarding
}

/// Parses both core `NebliiDeepLink` URLs and extended root-level `neblii://` routes.
public enum NebliiRootDeepLinkResolver: Sendable {
    /// Resolves a `neblii://` URL into a root navigation action, or `nil` if unsupported.
    public static func resolve(_ url: URL) -> NebliiRootDeepLinkAction? {
        if let coreLink = NebliiDeepLink.parse(url) {
            return .core(coreLink)
        }

        guard url.scheme?.lowercased() == "neblii" else {
            return nil
        }

        let host = url.host?.lowercased() ?? ""
        switch host {
        case "routines":
            return .core(.route(.routinesLibrary))
        case "widgets":
            return .widgetGuide
        case "legal":
            return .core(.route(.legalPrivacy))
        case "onboarding":
            return .onboarding
        case "routine":
            guard let routineID = extractUUID(from: url) else {
                return nil
            }
            return .core(.route(.routineDetail(routineID)))
        default:
            return nil
        }
    }

    private static func extractUUID(from url: URL) -> UUID? {
        guard let idString = url.pathComponents.first(where: { $0 != "/" }) else {
            return nil
        }
        return UUID(uuidString: idString)
    }
}

/// Application-wide coordinator bridging SwiftData state, `AppRouter`, widgets, and Live Activities.
@Observable
@MainActor
public final class NebliiRootCoordinator {
    public var router: AppRouter
    public var focusedTask: NebliiTask?
    public var isShowingWidgetGuide: Bool
    public var isVoiceActionBarPresented: Bool
    public private(set) var hasBootstrapped: Bool
    public private(set) var bootstrapErrorMessage: String?
    public let sharedDefaults: NebliiSharedDefaults
    public let liveActivityManager: NebliiLiveActivityManager
    public let todoViewModel: TodoInboxViewModel
    public let todayViewModel: TodayPlannerViewModel
    public let focusViewModel: FocusTimerViewModel
    public let aiCompanionViewModel: AICompanionViewModel
    public let quickVoiceController: NebliiQuickVoiceController

    // swiftlint:disable:next function_parameter_count
    public init(
        router: AppRouter? = nil,
        focusedTask: NebliiTask? = nil,
        isShowingWidgetGuide: Bool = false,
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        liveActivityManager: NebliiLiveActivityManager? = nil,
        todoViewModel: TodoInboxViewModel? = nil,
        todayViewModel: TodayPlannerViewModel? = nil,
        focusViewModel: FocusTimerViewModel? = nil,
        aiCompanionViewModel: AICompanionViewModel? = nil,
        quickVoiceController: NebliiQuickVoiceController? = nil
    ) {
        self.router = router ?? AppRouter()
        self.focusedTask = focusedTask
        self.isShowingWidgetGuide = isShowingWidgetGuide
        self.isVoiceActionBarPresented = false
        self.hasBootstrapped = false
        self.bootstrapErrorMessage = nil
        self.sharedDefaults = sharedDefaults
        self.liveActivityManager = liveActivityManager
            ?? NebliiLiveActivityManager(sharedDefaults: sharedDefaults)
        self.todoViewModel = todoViewModel ?? TodoInboxViewModel()
        self.todayViewModel = todayViewModel ?? TodayPlannerViewModel()
        self.focusViewModel = focusViewModel ?? FocusTimerViewModel(initialTask: focusedTask)
        let resolvedCompanion = aiCompanionViewModel ?? AICompanionViewModel(sharedDefaults: sharedDefaults)
        self.aiCompanionViewModel = resolvedCompanion
        self.quickVoiceController = quickVoiceController ?? NebliiQuickVoiceController(
            companionService: resolvedCompanion.companionService,
            sharedDefaults: sharedDefaults
        )
    }

    /// Idempotently initializes a local `UserProfile` (optionally seeding demo data), reconciles widgets, and syncs.
    public func bootstrapIfNeeded(
        in context: ModelContext,
        referenceDate: Date = Date(),
        seedDemoData: Bool = false
    ) {
        guard !hasBootstrapped else {
            return
        }

        do {
            if seedDemoData {
                try NebliiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
            }

            let existingProfiles = try context.fetch(FetchDescriptor<UserProfile>())
            let profile: UserProfile
            if let existing = existingProfiles.first {
                profile = existing
            } else {
                let created = UserProfile(hasCompletedOnboarding: false, createdAt: referenceDate)
                context.insert(created)
                try context.save()
                profile = created
            }

            router.isShowingOnboarding = !profile.hasCompletedOnboarding

            applyPendingWidgetMutations(in: context, referenceDate: referenceDate)

            let tasks = try context.fetch(
                FetchDescriptor<NebliiTask>(sortBy: [SortDescriptor(\.sortOrder)])
            )
            syncWidgetTasks(from: tasks, referenceDate: referenceDate)
            consumePendingDeepLinkIfNeeded()

            hasBootstrapped = true
            bootstrapErrorMessage = nil
        } catch {
            bootstrapErrorMessage = error.localizedDescription
        }
    }

    /// Applies queued widget/AppIntent task completions to SwiftData, resyncs widgets, and routes pending deep links.
    @discardableResult
    public func reconcileWidgetMutations(
        in context: ModelContext,
        referenceDate: Date = Date()
    ) -> Int {
        let appliedCount = applyPendingWidgetMutations(in: context, referenceDate: referenceDate)
        if appliedCount > 0 {
            if let tasks = try? context.fetch(
                FetchDescriptor<NebliiTask>(sortBy: [SortDescriptor(\.sortOrder)])
            ) {
                syncWidgetTasks(from: tasks, referenceDate: referenceDate)
            }
        }
        consumePendingDeepLinkIfNeeded()
        return appliedCount
    }

    /// Transitions directly into the Focus tab preconfigured for `task`.
    public func startFocus(for task: NebliiTask) {
        focusedTask = task
        router.selectedTab = .focus
        router.popToRoot()
        router.dismissSheet()
        isShowingWidgetGuide = false
        router.isShowingOnboarding = false
    }

    /// Pushes the detail screen for `task`.
    public func openTaskDetail(for task: NebliiTask) {
        router.push(.taskDetail(task.id))
    }

    /// Presents a modal `AppSheet` while clearing any conflicting sheets or onboarding covers.
    public func presentSheet(_ sheet: AppSheet) {
        isShowingWidgetGuide = false
        router.isShowingOnboarding = false
        router.present(sheet)
    }

    /// Presents the task composer modal for creating or editing a task.
    public func openTaskComposer(editing taskID: UUID? = nil) {
        presentSheet(.taskComposer(editingTaskID: taskID))
    }

    /// Opens the interactive Widget Gallery guide while dismissing conflicting modals.
    public func openWidgetGuide() {
        router.dismissSheet()
        router.isShowingOnboarding = false
        isShowingWidgetGuide = true
    }

    /// Replays onboarding full-screen cover while dismissing all active modal sheets.
    public func replayOnboarding() {
        router.dismissSheet()
        isShowingWidgetGuide = false
        router.isShowingOnboarding = true
    }

    /// Routes both core and extended `neblii://` deep links, returning `true` when handled.
    @discardableResult
    public func handleIncomingURL(_ url: URL) -> Bool {
        guard let action = NebliiRootDeepLinkResolver.resolve(url) else {
            return false
        }

        switch action {
        case .core(let deepLink):
            applyCoreDeepLink(deepLink)
        case .widgetGuide:
            openWidgetGuide()
        case .onboarding:
            replayOnboarding()
        }
        return true
    }

    /// Resolves the preferred `ColorScheme` from the active `UserProfile`.
    public func preferredColorScheme(for profile: UserProfile?) -> ColorScheme? {
        AppAppearancePreference(rawPreference: profile?.preferredAppearanceRaw ?? "system").colorScheme
    }

    /// Records a mood reflection and persists the context.
    public func recordMoodCheckIn(
        mood: MoodKind,
        energyLevel: Int,
        note: String,
        in context: ModelContext
    ) {
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let reflection = MoodReflection(
            mood: mood,
            energyLevel: energyLevel,
            note: trimmedNote
        )
        context.insert(reflection)

        do {
            try context.save()
        } catch {
            bootstrapErrorMessage = error.localizedDescription
        }
    }

    /// Fetches tasks on demand from `context` and syncs widget snapshots without requiring a root `@Query`.
    public func syncWidgetTasks(in context: ModelContext, referenceDate: Date = Date()) {
        do {
            let tasks = try context.fetch(
                FetchDescriptor<NebliiTask>(sortBy: [SortDescriptor(\.sortOrder)])
            )
            syncWidgetTasks(from: tasks, referenceDate: referenceDate)
        } catch {
            bootstrapErrorMessage = error.localizedDescription
        }
    }

    /// Filters today's tasks, writes snapshots to App Group defaults, and triggers a WidgetKit reload.
    public func syncWidgetTasks(from tasks: [NebliiTask], referenceDate: Date = Date()) {
        let filtered = TodayReshuffleEngine.filterTasks(
            tasks,
            forDay: referenceDate,
            includeAnytime: true,
            calendar: .current
        )
        let sorted = TodayReshuffleEngine.sortTasks(filtered, by: .chronological)
        let snapshots = sorted.map { WidgetTaskSnapshot(task: $0) }
        sharedDefaults.saveWidgetTasks(snapshots)
        liveActivityManager.reloadWidgets(at: referenceDate)
    }

    @discardableResult
    private func applyPendingWidgetMutations(
        in context: ModelContext,
        referenceDate: Date
    ) -> Int {
        let pending = sharedDefaults.loadPendingTaskCompletions()
        guard !pending.isEmpty else {
            return 0
        }

        do {
            let tasks = try context.fetch(FetchDescriptor<NebliiTask>())
            var updatedCount = 0
            for task in tasks {
                guard let targetCompleted = pending[task.id] else {
                    continue
                }
                if task.isCompleted != targetCompleted {
                    task.isCompleted = targetCompleted
                    task.completedAt = targetCompleted ? referenceDate : nil
                    updatedCount += 1
                }
            }
            if updatedCount > 0 {
                try context.save()
            }
            sharedDefaults.clearPendingTaskCompletions()
            return updatedCount
        } catch {
            bootstrapErrorMessage = error.localizedDescription
            return 0
        }
    }

    private func consumePendingDeepLinkIfNeeded() {
        guard let urlString = sharedDefaults.consumePendingDeepLink(),
              let url = URL(string: urlString) else {
            return
        }
        handleIncomingURL(url)
    }

    private func applyCoreDeepLink(_ deepLink: NebliiDeepLink) {
        isShowingWidgetGuide = false
        router.isShowingOnboarding = false

        switch deepLink {
        case .tab(let tab):
            router.selectedTab = tab
            router.popToRoot()
            router.dismissSheet()
        case .aiCompanion:
            presentSheet(.aiCompanion)
        case .task(let taskID):
            router.selectedTab = .today
            router.navigationPath = [.taskDetail(taskID)]
            router.dismissSheet()
        case .route(let route):
            router.push(route)
            router.dismissSheet()
        }
    }
}

public extension NebliiRootCoordinator {
    /// Expands the global hold-to-speak voice action bar from the LLM orb icon and begins listening.
    func presentVoiceActionBar() {
        quickVoiceController.language = aiCompanionViewModel.selectedLanguage
        isVoiceActionBarPresented = true
        quickVoiceController.startListening()
    }

    /// Dismisses the global voice action bar and cancels any active speech or inference task.
    func dismissVoiceActionBar() {
        quickVoiceController.dismiss()
        isVoiceActionBarPresented = false
    }

    /// Transfers the quick voice command exchange into the full AI Companion tab and opens it.
    func openVoiceExchangeInChat() {
        if let response = quickVoiceController.lastInferenceResponse,
           !quickVoiceController.transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            aiCompanionViewModel.appendQuickVoiceExchange(
                userTranscript: quickVoiceController.transcript,
                response: response
            )
        }
        dismissVoiceActionBar()
        router.isAICompanionSelected = true
    }
}
