# Yolloa

Native iOS 18.0 SwiftUI, SwiftData, WidgetKit, ActivityKit, and AppIntents implementation of Yolloa's visual daily planner covering all 34 UILand user flows, built with Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY: complete`).

## Architecture Overview

- **Targets (`project.yml`)**:
  - `YolloaApp`: Main iOS application (`com.yolloa.app`) targeting iOS 18.0 with Swift 6 strict concurrency.
  - `YolloaWidgets`: WidgetKit + ActivityKit extension (`com.yolloa.app.widgets`) sharing `YolloaFocusActivityAttributes` and App Group `group.com.yolloa.shared`.
  - `YolloaAppTests`: Unit and integration XCTest bundle hosted by `YolloaApp`.
- **Root Integration Wiring (`YolloaApp/App/` & `YolloaApp/RootWiring/`)**:
  - `YolloaApp.swift`: Safe `ModelContainer` initialization with persistent-to-in-memory fallback and non-crashing recovery UI (`YolloaContainerRecoveryView`).
  - `YolloaRootCoordinator.swift`: `@Observable @MainActor` coordinator managing idempotent `YolloaSeedStore` bootstrapping, onboarding gating, Focus handoff, mood/trophy updates, account deletion reset, WidgetKit snapshot sync, and extended `yolloa://` deep-link resolution (`YolloaRootDeepLinkResolver`).
  - `YolloaRootContainerView.swift`: Mounts `NavigationStack`, `YolloaTabShellView` (To-do, Today, Focus, Progress), `.navigationDestination(for: AppRoute.self)`, `.sheet(item:)`, Widget Guide sheet, Learn Hub sheet, onboarding `.fullScreenCover`, `.preferredColorScheme`, and `.onOpenURL`.
  - `YolloaRouteDestinationView.swift` & `YolloaSheetDestinationView.swift`: Route all 10 `AppRoute` cases and all 5 `AppSheet` cases to production views with graceful missing-entity fallbacks.
- **Design System & Accessibility (`YolloaApp/DesignSystem/`)**:
  - Adaptive daylight and dark palette (`YolloaColor`), pastel category badges (`YolloaBadgeColor`), New York serif + SF Pro Dynamic Type tokens (`YolloaTypography`), spacing/radius scales (`YolloaSpacing`, `YolloaRadius`).
  - Reusable components: `YolloaPrimaryButton`, `YolloaSecondaryButton`, `YolloaIconBadge`, `YolloaSectionPillHeader`, `YolloaProgressTrack`, `YolloaOrbMascotView`, `SlideToUnlockBar`, `.yolloaCardStyle()`, and `.yolloaGlassSurface()`.
  - Minimum 44×44pt touch targets, VoiceOver labels/hints/values, `@Environment(\.accessibilityReduceMotion)`, and `@Environment(\.accessibilityReduceTransparency)` solid-surface fallbacks across every translucent/glass view.

## All 34 UILand User Flows Mapped to Source

| # | User Flow | Primary Source Files |
|---|-----------|----------------------|
| 1 | Editorial Welcome Onboarding | `YolloaApp/Features/Onboarding/OnboardingFlowView.swift`, `OnboardingStepViews.swift` |
| 2 | Planning Style Personalization | `YolloaApp/Features/Onboarding/OnboardingModels.swift`, `OnboardingStepViews.swift` |
| 3 | Starter Routine Chips & Recommendations | `YolloaApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingStepViews.swift` |
| 4 | Notification Permission Prompt | `YolloaApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingFlowView.swift` |
| 5 | First Ignition Milestone Slide-to-Unlock | `YolloaApp/DesignSystem/SlideToUnlockBar.swift`, `YolloaApp/Features/Onboarding/OnboardingStepViews.swift` |
| 6 | Sign in with Apple | `YolloaApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 7 | Email Sign-In, Guest Flow & Account Deletion | `YolloaApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 8 | Floating Liquid Glass 4-Tab Shell & AI Orb Dock | `YolloaApp/Navigation/YolloaTabShellView.swift`, `AppTab.swift`, `AppRouter.swift` |
| 9 | Today Visual Timeline & Collapsible Sections | `YolloaApp/Features/Today/TodayPlannerView.swift`, `TodayTaskRowView.swift`, `TodayPlannerViewModel.swift` |
| 10 | Interactive 7-Day Week Strip & Date Switching | `YolloaApp/Features/Today/TodayWeekStripView.swift`, `TodayPlannerHeaderView.swift` |
| 11 | Smart Task Reshuffle & Buffer Repacking | `YolloaApp/Features/Today/TodayReshuffleEngine.swift`, `TodayPlannerViewModel.swift` |
| 12 | Schedule Sheet & Move-to-Tomorrow | `YolloaApp/Features/Today/TodayScheduleSheet.swift`, `TodayPlannerViewModel.swift` |
| 13 | Deep Link Routing (`yolloa://`) | `YolloaApp/Navigation/AppRoute.swift`, `YolloaApp/RootWiring/YolloaRootCoordinator.swift` |
| 14 | Anytime To-Do Inbox, Search & Sorting | `YolloaApp/Features/TodoInbox/TodoInboxView.swift`, `TodoOrganizationEngine.swift`, `TodoInboxViewModel.swift` |
| 15 | Custom Task Lists, Pinning & Category Chips | `YolloaApp/Features/TodoInbox/TodoInboxShelfViews.swift`, `TodoListEditorSheet.swift` |
| 16 | Task Detail Editor, Subtasks & Undo Deletion | `YolloaApp/Features/TodoInbox/TodoTaskDetailView.swift`, `TodoTaskDetailSections.swift`, `TodoTaskRowCard.swift` |
| 17 | Visual Task Composer (Create & Edit) | `YolloaApp/Features/TaskComposer/TaskComposerView.swift`, `TaskComposerViewModel.swift`, `TaskComposerComponents.swift`, `TaskComposerDetailCards.swift` |
| 18 | Voice-to-Task Capture | `YolloaApp/Features/TaskComposer/TaskVoiceCaptureClient.swift`, `TaskComposerViewModel.swift` |
| 19 | Smart Subtask Breakdown Suggestions | `YolloaApp/Features/TaskComposer/TaskBreakdownEngine.swift` |
| 20 | Visual Focus Ring Timer & Presets | `YolloaApp/Features/FocusTimer/FocusTimerView.swift`, `FocusRingView.swift`, `FocusPresetSheet.swift`, `FocusTimerEngine.swift` |
| 21 | Ambient Soundscape Picker | `YolloaApp/Features/FocusTimer/FocusSoundscapeSheet.swift`, `FocusSoundscapeService.swift` |
| 22 | Focus Session Completion Summary | `YolloaApp/Features/FocusTimer/FocusCompletionView.swift`, `FocusTimerViewModel.swift` |
| 23 | Cosmic AI Companion & Brain-Dump Proposals | `YolloaApp/Features/AICompanion/AICompanionView.swift`, `AICompanionPlannerEngine.swift`, `AICompanionViewModel.swift`, `AICompanionProposalCard.swift`, `AICompanionMessageRow.swift`, `AICompanionInputBar.swift` |
| 24 | Progress Dashboard, Streaks & Weekly Bars | `YolloaApp/Features/Progress/ProgressHubView.swift`, `ProgressAnalyticsEngine.swift`, `ProgressInsightCards.swift` |
| 25 | Mood & Energy Check-In Sheet | `YolloaApp/Features/Progress/ProgressMoodSheetView.swift`, `ProgressViewModel.swift` |
| 26 | Milestone Trophy Gallery & Slide-to-Unlock | `YolloaApp/Features/Progress/ProgressTrophyUnlockSheet.swift`, `ProgressTrophyOrbView.swift`, `ProgressGallerySections.swift` |
| 27 | Routines Library, Detail & Custom Routine Editor | `YolloaApp/Features/Routines/RoutinesLibraryView.swift`, `RoutineDetailView.swift`, `RoutineEditorView.swift`, `RoutinesCatalogEngine.swift`, `RoutinesCatalogData.swift`, `RoutinesViewModel.swift` |
| 28 | Learn Hub Micro-Guides & Read Progress | `YolloaApp/Features/Learn/LearnHubView.swift`, `LearnCatalog.swift` |
| 29 | Calendar Sync (Apple, Google & Custom Feeds) | `YolloaApp/Features/Calendars/CalendarSettingsView.swift`, `CalendarSyncEngine.swift`, `CalendarProviderClients.swift`, `CalendarsViewModel.swift`, `CalendarsViewModelSync.swift`, `AddCalendarSheet.swift`, `GoogleCalendarConnectSheet.swift` |
| 30 | Yolloa Pro StoreKit 2 Paywall & Restore | `YolloaApp/Features/Paywall/PaywallView.swift`, `PaywallViewModel.swift`, `PaywallPlanCards.swift`, `StoreKitPurchaseClient.swift` |
| 31 | Interactive Add-a-Widget & Live Activity Guide | `YolloaApp/SystemIntegrations/WidgetGalleryGuideView.swift`, `WidgetGalleryPreviewCards.swift`, `YolloaLiveActivityManager.swift` |
| 32 | App Settings, Preferences, Export JSON & Reset | `YolloaApp/Features/Settings/AppSettingsView.swift`, `SettingsViewModel.swift`, `SettingsPreferencesCard.swift`, `SettingsSectionCards.swift` |
| 33 | Privacy, Terms, Data Safety & Licenses | `YolloaApp/Features/Settings/LegalPrivacyView.swift`, `SettingsModels.swift` |
| 34 | Desktop Web Companion Pairing | `YolloaApp/Features/Settings/DesktopCompanionView.swift`, `SettingsModels.swift` |

## Supported Deep Links (`yolloa://`)

- Tabs: `yolloa://today`, `yolloa://todo`, `yolloa://focus`, `yolloa://progress`
- Modals & Sheets: `yolloa://ai`, `yolloa://widgets`, `yolloa://learn`, `yolloa://onboarding`
- Stack Routes: `yolloa://settings`, `yolloa://paywall`, `yolloa://calendars`, `yolloa://routines`, `yolloa://desktop`, `yolloa://legal`, `yolloa://account`
- Entity Routes: `yolloa://task/<uuid>`, `yolloa://routine/<uuid>`, `yolloa://lesson/<uuid>`

## WidgetKit, Live Activities & AppIntents

- **App Group Container (`YolloaApp/Persistence/YolloaPersistence.swift`)**: `YolloaSharedDefaults` stores `WidgetTaskSnapshot` arrays and `FocusActivitySnapshot` state under `group.com.yolloa.shared`.
- **Home & Lock Screen Widgets (`YolloaWidgets/YolloaTodayWidget.swift`, `YolloaWidgetStore.swift`)**: Supports `.systemSmall`, `.systemMedium`, `.accessoryCircular`, and `.accessoryRectangular` families with interactive task completion via `ToggleWidgetTaskIntent`.
- **Focus Live Activity (`YolloaWidgets/YolloaFocusLiveActivity.swift`, `YolloaFocusActivityAttributes.swift`, `YolloaLiveActivityManager.swift`)**: Dynamic Island (expanded, compact, minimal) and Lock Screen / StandBy countdown timer synced from `YolloaLiveActivityManager`.
- **Siri & Shortcuts (`YolloaApp/SystemIntegrations/YolloaAppIntents.swift`)**: `YolloaCompleteNextTaskIntent`, `YolloaStartQuickFocusIntent`, `YolloaOpenTodayIntent`, and `YolloaAppShortcuts`, backed by `YolloaWidgetIntentEngine`.

## SwiftData Schema

`YolloaModelContainerFactory` (`YolloaApp/Persistence/YolloaPersistence.swift`) registers 10 `@Model` entities:

- `YolloaTask` & `SubTask` (`YolloaApp/Models/YolloaTask.swift`)
- `TaskList` (`YolloaApp/Models/TaskList.swift`)
- `RoutineTemplate` & `RoutineStep` (`YolloaApp/Models/RoutineModels.swift`)
- `FocusSessionRecord`, `MoodReflection` & `TrophyRecord` (`YolloaApp/Models/ProgressModels.swift`)
- `CalendarConnection` & `UserProfile` (`YolloaApp/Models/AccountAndCalendarModels.swift`)

`YolloaSeedStore.seedIfNeeded(in:referenceDate:)` idempotently seeds demo lists, tasks, built-in routines, milestone trophies, calendar feeds, and a default `UserProfile`.

## Local Verification & CI

Run the static Swift verifier and its Python unit tests locally on Linux or macOS:

```bash
python3 -m unittest discover -s scripts/tests -v
python3 scripts/verify_swift.py --root . --strict --audit-branches
```

GitHub Actions (`.github/workflows/ios-ci.yml`) runs two stages:
1. `static-verification` (`ubuntu-latest`): Runs `scripts/tests` and `python3 scripts/verify_swift.py --root . --strict`.
2. `ios-build-and-test` (`macos-15`, Xcode 16.2): Runs `swiftlint lint --strict`, generates `Yolloa.xcodeproj` via `xcodegen generate --spec project.yml`, boots an iOS 18 Simulator, and runs `xcodebuild test -project Yolloa.xcodeproj -scheme YolloaApp`.
