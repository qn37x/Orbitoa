import Foundation
import Observation
import SwiftData
import SwiftUI

/// Extended deep-link targets resolved by `LiviiRootDeepLinkResolver`.
public enum LiviiRootDeepLinkAction: Equatable, Sendable {
    case core(LiviiDeepLink)
    case widgetGuide
    case onboarding
}

/// Parses both core `LiviiDeepLink` URLs and extended root-level `livii://` routes.
public enum LiviiRootDeepLinkResolver: Sendable {
    /// Resolves a `livii://` URL into a root navigation action, or `nil` if unsupported.
    public static func resolve(_ url: URL) -> LiviiRootDeepLinkAction? {
        if let coreLink = LiviiDeepLink.parse(url) {
            return .core(coreLink)
        }

        guard url.scheme?.lowercased() == "livii" else {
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
public final class LiviiRootCoordinator {
    public var router: AppRouter
    public var focusedTask: LiviiTask?
    public var isShowingWidgetGuide: Bool
    public var isShowingPaywall: Bool
    public var isVoiceActionBarPresented: Bool
    public private(set) var hasBootstrapped: Bool
    public private(set) var bootstrapErrorMessage: String?
    public let sharedDefaults: LiviiSharedDefaults
    public let liveActivityManager: LiviiLiveActivityManager
    public let todoViewModel: TodoInboxViewModel
    public let todayViewModel: TodayPlannerViewModel
    public let focusViewModel: FocusTimerViewModel
    public let storeManager: LiviiStoreManager
    public let reviewPromptManager: LiviiReviewPromptManager
    public let aiCompanionViewModel: AICompanionViewModel
    public let quickVoiceController: LiviiQuickVoiceController

    public init(
        router: AppRouter? = nil,
        focusedTask: LiviiTask? = nil,
        isShowingWidgetGuide: Bool = false,
        sharedDefaults: LiviiSharedDefaults = LiviiSharedDefaults(),
        liveActivityManager: LiviiLiveActivityManager? = nil,
        todoViewModel: TodoInboxViewModel? = nil,
        todayViewModel: TodayPlannerViewModel? = nil,
        focusViewModel: FocusTimerViewModel? = nil,
        storeManager: LiviiStoreManager? = nil,
        reviewPromptManager: LiviiReviewPromptManager? = nil,
        aiCompanionViewModel: AICompanionViewModel? = nil,
        quickVoiceController: LiviiQuickVoiceController? = nil
    ) {
        self.router = router ?? AppRouter()
        self.focusedTask = focusedTask
        self.isShowingWidgetGuide = isShowingWidgetGuide
        self.isShowingPaywall = false
        self.isVoiceActionBarPresented = false
        self.hasBootstrapped = false
        self.bootstrapErrorMessage = nil
        self.sharedDefaults = sharedDefaults
        self.liveActivityManager = liveActivityManager
            ?? LiviiLiveActivityManager(sharedDefaults: sharedDefaults)
        self.todoViewModel = todoViewModel ?? TodoInboxViewModel()
        self.todayViewModel = todayViewModel ?? TodayPlannerViewModel()
        self.focusViewModel = focusViewModel ?? FocusTimerViewModel(initialTask: focusedTask)
        let entitlementStore = LiviiEntitlementStore(sharedDefaults: sharedDefaults)
        let resolvedStore = storeManager ?? LiviiStoreManager(persistence: entitlementStore)
        let resolvedReview = reviewPromptManager ?? LiviiReviewPromptManager(persistence: entitlementStore)
        self.storeManager = resolvedStore
        self.reviewPromptManager = resolvedReview
        let resolvedCompanion = aiCompanionViewModel ?? AICompanionViewModel(
            sharedDefaults: sharedDefaults,
            storeManager: resolvedStore,
            reviewPromptManager: resolvedReview
        )
        self.aiCompanionViewModel = resolvedCompanion
        self.quickVoiceController = quickVoiceController ?? LiviiQuickVoiceController(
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
        aiCompanionViewModel.attachModelContextIfNeeded(context)

        do {
            if seedDemoData {
                try LiviiSeedStore.seedIfNeeded(in: context, referenceDate: referenceDate)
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
            if profile.hasCompletedOnboarding {
                storeManager.startFreeTrialIfNeeded()
            }

            applyPendingWidgetMutations(in: context, referenceDate: referenceDate)

            let tasks = try context.fetch(
                FetchDescriptor<LiviiTask>(sortBy: [SortDescriptor(\.sortOrder)])
            )
            syncWidgetTasks(from: tasks, referenceDate: referenceDate)
            consumePendingDeepLinkIfNeeded()
            evaluateTrialPaywallIfNeeded()

            hasBootstrapped = true
            bootstrapErrorMessage = nil
        } catch {
            LiviiPersistenceLog.error("Root bootstrap failed: \(error.localizedDescription)")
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
                FetchDescriptor<LiviiTask>(sortBy: [SortDescriptor(\.sortOrder)])
            ) {
                syncWidgetTasks(from: tasks, referenceDate: referenceDate)
            }
        }
        consumePendingDeepLinkIfNeeded()
        return appliedCount
    }

    /// Transitions directly into the Focus tab preconfigured for `task`.
    public func startFocus(for task: LiviiTask) {
        focusedTask = task
        router.selectedTab = .focus
        router.popToRoot()
        router.dismissSheet()
        isShowingWidgetGuide = false
        isShowingPaywall = false
        router.isShowingOnboarding = false
    }

    /// Pushes the detail screen for `task`.
    public func openTaskDetail(for task: LiviiTask) {
        router.push(.taskDetail(task.id))
    }

    /// Presents a modal `AppSheet` while clearing any conflicting sheets or onboarding covers.
    public func presentSheet(_ sheet: AppSheet) {
        isShowingWidgetGuide = false
        isShowingPaywall = false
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
        isShowingPaywall = false
        router.isShowingOnboarding = false
        isShowingWidgetGuide = true
    }

    /// Replays onboarding full-screen cover while dismissing all active modal sheets.
    public func replayOnboarding() {
        router.dismissSheet()
        isShowingWidgetGuide = false
        isShowingPaywall = false
        router.isShowingOnboarding = true
    }

    /// Routes both core and extended `livii://` deep links, returning `true` when handled.
    @discardableResult
    public func handleIncomingURL(_ url: URL) -> Bool {
        guard let action = LiviiRootDeepLinkResolver.resolve(url) else {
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
                FetchDescriptor<LiviiTask>(sortBy: [SortDescriptor(\.sortOrder)])
            )
            syncWidgetTasks(from: tasks, referenceDate: referenceDate)
        } catch {
            bootstrapErrorMessage = error.localizedDescription
        }
    }

    /// Filters today's tasks, writes snapshots to App Group defaults, and triggers a WidgetKit reload.
    public func syncWidgetTasks(from tasks: [LiviiTask], referenceDate: Date = Date()) {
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
}

private extension LiviiRootCoordinator {
    @discardableResult
    func applyPendingWidgetMutations(
        in context: ModelContext,
        referenceDate: Date
    ) -> Int {
        let pending = sharedDefaults.loadPendingTaskCompletions()
        guard !pending.isEmpty else {
            return 0
        }

        do {
            let tasks = try context.fetch(FetchDescriptor<LiviiTask>())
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

    func consumePendingDeepLinkIfNeeded() {
        guard let urlString = sharedDefaults.consumePendingDeepLink(),
              let url = URL(string: urlString) else {
            return
        }
        handleIncomingURL(url)
    }

    func applyCoreDeepLink(_ deepLink: LiviiDeepLink) {
        isShowingWidgetGuide = false
        isShowingPaywall = false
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

public extension LiviiRootCoordinator {
    /// Finishes onboarding and starts the 7-day unlimited free trial clock.
    func completeOnboardingFlow() {
        router.isShowingOnboarding = false
        storeManager.startFreeTrialIfNeeded()
    }

    /// Presents the paywall once automatically after the 7-day trial expires so users can unlock or stay in limited mode.
    func evaluateTrialPaywallIfNeeded() {
        guard !router.isShowingOnboarding,
              router.activeSheet == nil,
              !isShowingWidgetGuide,
              storeManager.shouldAutoPresentExpiredPaywall else {
            return
        }
        storeManager.markTrialExpiredPaywallShown()
        isShowingPaywall = true
    }

    /// Expands the global hold-to-speak voice action bar from the LLM orb icon and begins listening.
    func presentVoiceActionBar() {
        guard storeManager.canStartRealTurn() else {
            isShowingPaywall = true
            LiviiHaptics.lightImpact()
            return
        }
        quickVoiceController.language = aiCompanionViewModel.selectedLanguage
        isVoiceActionBarPresented = true
        quickVoiceController.startListening()
    }

    /// Dismisses the global voice action bar and cancels any active speech or inference task.
    func dismissVoiceActionBar() {
        quickVoiceController.dismiss()
        isVoiceActionBarPresented = false
    }

    /// Stops quick voice dictation, starts a brand-new AI chat, and sends the dictated prompt to the LLM.
    func submitQuickVoiceIntoNewChat(
        in context: ModelContext,
        referenceDate: Date = Date()
    ) {
        let trimmed = quickVoiceController.finishListeningAndCaptureTranscript()
        guard !trimmed.isEmpty else {
            quickVoiceController.reportEmptyTranscript()
            return
        }
        dismissVoiceActionBar()
        aiCompanionViewModel.attachModelContextIfNeeded(context)
        _ = aiCompanionViewModel.startNewChat(at: referenceDate)
        aiCompanionViewModel.draftText = trimmed
        router.isAICompanionSelected = true
        let existingTasks = (try? context.fetch(
            FetchDescriptor<LiviiTask>(sortBy: [SortDescriptor(\.sortOrder)])
        )) ?? []
        aiCompanionViewModel.enqueueMultimodalTurn(
            existingTasks: existingTasks,
            in: context,
            referenceDate: referenceDate
        )
    }

    /// Transfers the quick voice command exchange into the full AI Companion tab and opens it.
    func openVoiceExchangeInChat(in context: ModelContext? = nil) {
             if let context {
                            aiCompanionViewModel.attachModelContextIfNeeded(context)
             }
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
