# Tiimo

Native iOS 18.0 SwiftUI, SwiftData, WidgetKit, ActivityKit, and AppIntents implementation of Tiimo's visual daily planner covering all 34 UILand user flows, built with Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY: complete`).

## Architecture Overview

- **Targets (`project.yml`)**:
  - `TiimoApp`: Main iOS application (`com.tiimoclone.app`) targeting iOS 18.0 with Swift 6 strict concurrency.
  - `TiimoWidgets`: WidgetKit + ActivityKit extension (`com.tiimoclone.app.widgets`) sharing `TiimoFocusActivityAttributes` and App Group `group.com.tiimoclone.shared`.
  - `TiimoAppTests`: Unit and integration XCTest bundle hosted by `TiimoApp`.
- **Root Integration Wiring (`TiimoApp/App/` & `TiimoApp/RootWiring/`)**:
  - `TiimoApp.swift`: Safe `ModelContainer` initialization with persistent-to-in-memory fallback and non-crashing recovery UI (`TiimoContainerRecoveryView`).
  - `TiimoRootCoordinator.swift`: `@Observable @MainActor` coordinator managing idempotent `TiimoSeedStore` bootstrapping, onboarding gating, Focus handoff, mood/trophy updates, account deletion reset, WidgetKit snapshot sync, and extended `tiimo://` deep-link resolution (`TiimoRootDeepLinkResolver`).
  - `TiimoRootContainerView.swift`: Mounts `NavigationStack`, `TiimoTabShellView` (To-do, Today, Focus, Progress), `.navigationDestination(for: AppRoute.self)`, `.sheet(item:)`, Widget Guide sheet, Learn Hub sheet, onboarding `.fullScreenCover`, `.preferredColorScheme`, and `.onOpenURL`.
  - `TiimoRouteDestinationView.swift` & `TiimoSheetDestinationView.swift`: Route all 10 `AppRoute` cases and all 5 `AppSheet` cases to production views with graceful missing-entity fallbacks.
- **Design System & Accessibility (`TiimoApp/DesignSystem/`)**:
  - Adaptive daylight and dark palette (`TiimoColor`), pastel category badges (`TiimoBadgeColor`), New York serif + SF Pro Dynamic Type tokens (`TiimoTypography`), spacing/radius scales (`TiimoSpacing`, `TiimoRadius`).
  - Reusable components: `TiimoPrimaryButton`, `TiimoSecondaryButton`, `TiimoIconBadge`, `TiimoSectionPillHeader`, `TiimoProgressTrack`, `TiimoOrbMascotView`, `SlideToUnlockBar`, `.tiimoCardStyle()`, and `.tiimoGlassSurface()`.
  - Minimum 44×44pt touch targets, VoiceOver labels/hints/values, `@Environment(\.accessibilityReduceMotion)`, and `@Environment(\.accessibilityReduceTransparency)` solid-surface fallbacks across every translucent/glass view.

## All 34 UILand User Flows Mapped to Source

| # | User Flow | Primary Source Files |
|---|-----------|----------------------|
| 1 | Editorial Welcome Onboarding | `TiimoApp/Features/Onboarding/OnboardingFlowView.swift`, `OnboardingStepViews.swift` |
| 2 | Planning Style Personalization | `TiimoApp/Features/Onboarding/OnboardingModels.swift`, `OnboardingStepViews.swift` |
| 3 | Starter Routine Chips & Recommendations | `TiimoApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingStepViews.swift` |
| 4 | Notification Permission Prompt | `TiimoApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingFlowView.swift` |
| 5 | First Ignition Milestone Slide-to-Unlock | `TiimoApp/DesignSystem/SlideToUnlockBar.swift`, `TiimoApp/Features/Onboarding/OnboardingStepViews.swift` |
| 6 | Sign in with Apple | `TiimoApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 7 | Email Sign-In, Guest Flow & Account Deletion | `TiimoApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 8 | Floating Liquid Glass 4-Tab Shell & AI Orb Dock | `TiimoApp/Navigation/TiimoTabShellView.swift`, `AppTab.swift`, `AppRouter.swift` |
| 9 | Today Visual Timeline & Collapsible Sections | `TiimoApp/Features/Today/TodayPlannerView.swift`, `TodayTaskRowView.swift`, `TodayPlannerViewModel.swift` |
| 10 | Interactive 7-Day Week Strip & Date Switching | `TiimoApp/Features/Today/TodayWeekStripView.swift`, `TodayPlannerHeaderView.swift` |
| 11 | Smart Task Reshuffle & Buffer Repacking | `TiimoApp/Features/Today/TodayReshuffleEngine.swift`, `TodayPlannerViewModel.swift` |
| 12 | Schedule Sheet & Move-to-Tomorrow | `TiimoApp/Features/Today/TodayScheduleSheet.swift`, `TodayPlannerViewModel.swift` |
| 13 | Deep Link Routing (`tiimo://`) | `TiimoApp/Navigation/AppRoute.swift`, `TiimoApp/RootWiring/TiimoRootCoordinator.swift` |
| 14 | Anytime To-Do Inbox, Search & Sorting | `TiimoApp/Features/TodoInbox/TodoInboxView.swift`, `TodoOrganizationEngine.swift`, `TodoInboxViewModel.swift` |
| 15 | Custom Task Lists, Pinning & Category Chips | `TiimoApp/Features/TodoInbox/TodoInboxShelfViews.swift`, `TodoListEditorSheet.swift` |
| 16 | Task Detail Editor, Subtasks & Undo Deletion | `TiimoApp/Features/TodoInbox/TodoTaskDetailView.swift`, `TodoTaskDetailSections.swift`, `TodoTaskRowCard.swift` |
| 17 | Visual Task Composer (Create & Edit) | `TiimoApp/Features/TaskComposer/TaskComposerView.swift`, `TaskComposerViewModel.swift`, `TaskComposerComponents.swift`, `TaskComposerDetailCards.swift` |
| 18 | Voice-to-Task Capture | `TiimoApp/Features/TaskComposer/TaskVoiceCaptureClient.swift`, `TaskComposerViewModel.swift` |
| 19 | Smart Subtask Breakdown Suggestions | `TiimoApp/Features/TaskComposer/TaskBreakdownEngine.swift` |
| 20 | Visual Focus Ring Timer & Presets | `TiimoApp/Features/FocusTimer/FocusTimerView.swift`, `FocusRingView.swift`, `FocusPresetSheet.swift`, `FocusTimerEngine.swift` |
| 21 | Ambient Soundscape Picker | `TiimoApp/Features/FocusTimer/FocusSoundscapeSheet.swift`, `FocusSoundscapeService.swift` |
| 22 | Focus Session Completion Summary | `TiimoApp/Features/FocusTimer/FocusCompletionView.swift`, `FocusTimerViewModel.swift` |
| 23 | Cosmic AI Companion & Brain-Dump Proposals | `TiimoApp/Features/AICompanion/AICompanionView.swift`, `AICompanionPlannerEngine.swift`, `AICompanionViewModel.swift`, `AICompanionProposalCard.swift`, `AICompanionMessageRow.swift`, `AICompanionInputBar.swift` |
| 24 | Progress Dashboard, Streaks & Weekly Bars | `TiimoApp/Features/Progress/ProgressHubView.swift`, `ProgressAnalyticsEngine.swift`, `ProgressInsightCards.swift` |
| 25 | Mood & Energy Check-In Sheet | `TiimoApp/Features/Progress/ProgressMoodSheetView.swift`, `ProgressViewModel.swift` |
| 26 | Milestone Trophy Gallery & Slide-to-Unlock | `TiimoApp/Features/Progress/ProgressTrophyUnlockSheet.swift`, `ProgressTrophyOrbView.swift`, `ProgressGallerySections.swift` |
| 27 | Routines Library, Detail & Custom Routine Editor | `TiimoApp/Features/Routines/RoutinesLibraryView.swift`, `RoutineDetailView.swift`, `RoutineEditorView.swift`, `RoutinesCatalogEngine.swift`, `RoutinesCatalogData.swift`, `RoutinesViewModel.swift` |
| 28 | Learn Hub Micro-Guides & Read Progress | `TiimoApp/Features/Learn/LearnHubView.swift`, `LearnCatalog.swift` |
| 29 | Calendar Sync (Apple, Google & Custom Feeds) | `TiimoApp/Features/Calendars/CalendarSettingsView.swift`, `CalendarSyncEngine.swift`, `CalendarProviderClients.swift`, `CalendarsViewModel.swift`, `CalendarsViewModelSync.swift`, `AddCalendarSheet.swift`, `GoogleCalendarConnectSheet.swift` |
| 30 | Tiimo Pro StoreKit 2 Paywall & Restore | `TiimoApp/Features/Paywall/PaywallView.swift`, `PaywallViewModel.swift`, `PaywallPlanCards.swift`, `StoreKitPurchaseClient.swift` |
| 31 | Interactive Add-a-Widget & Live Activity Guide | `TiimoApp/SystemIntegrations/WidgetGalleryGuideView.swift`, `WidgetGalleryPreviewCards.swift`, `TiimoLiveActivityManager.swift` |
| 32 | App Settings, Preferences, Export JSON & Reset | `TiimoApp/Features/Settings/AppSettingsView.swift`, `SettingsViewModel.swift`, `SettingsPreferencesCard.swift`, `SettingsSectionCards.swift` |
| 33 | Privacy, Terms, Data Safety & Licenses | `TiimoApp/Features/Settings/LegalPrivacyView.swift`, `SettingsModels.swift` |
| 34 | Desktop Web Companion Pairing | `TiimoApp/Features/Settings/DesktopCompanionView.swift`, `SettingsModels.swift` |

## Supported Deep Links (`tiimo://`)

- Tabs: `tiimo://today`, `tiimo://todo`, `tiimo://focus`, `tiimo://progress`
- Modals & Sheets: `tiimo://ai`, `tiimo://widgets`, `tiimo://learn`, `tiimo://onboarding`
- Stack Routes: `tiimo://settings`, `tiimo://paywall`, `tiimo://calendars`, `tiimo://routines`, `tiimo://desktop`, `tiimo://legal`, `tiimo://account`
- Entity Routes: `tiimo://task/<uuid>`, `tiimo://routine/<uuid>`, `tiimo://lesson/<uuid>`

## WidgetKit, Live Activities & AppIntents

- **App Group Container (`TiimoApp/Persistence/TiimoPersistence.swift`)**: `TiimoSharedDefaults` stores `WidgetTaskSnapshot` arrays and `FocusActivitySnapshot` state under `group.com.tiimoclone.shared`.
- **Home & Lock Screen Widgets (`TiimoWidgets/TiimoTodayWidget.swift`, `TiimoWidgetStore.swift`)**: Supports `.systemSmall`, `.systemMedium`, `.accessoryCircular`, and `.accessoryRectangular` families with interactive task completion via `ToggleWidgetTaskIntent`.
- **Focus Live Activity (`TiimoWidgets/TiimoFocusLiveActivity.swift`, `TiimoFocusActivityAttributes.swift`, `TiimoLiveActivityManager.swift`)**: Dynamic Island (expanded, compact, minimal) and Lock Screen / StandBy countdown timer synced from `TiimoLiveActivityManager`.
- **Siri & Shortcuts (`TiimoApp/SystemIntegrations/TiimoAppIntents.swift`)**: `TiimoCompleteNextTaskIntent`, `TiimoStartQuickFocusIntent`, `TiimoOpenTodayIntent`, and `TiimoAppShortcuts`, backed by `TiimoWidgetIntentEngine`.

## SwiftData Schema

`TiimoModelContainerFactory` (`TiimoApp/Persistence/TiimoPersistence.swift`) registers 10 `@Model` entities:

- `TiimoTask` & `SubTask` (`TiimoApp/Models/TiimoTask.swift`)
- `TaskList` (`TiimoApp/Models/TaskList.swift`)
- `RoutineTemplate` & `RoutineStep` (`TiimoApp/Models/RoutineModels.swift`)
- `FocusSessionRecord`, `MoodReflection` & `TrophyRecord` (`TiimoApp/Models/ProgressModels.swift`)
- `CalendarConnection` & `UserProfile` (`TiimoApp/Models/AccountAndCalendarModels.swift`)

`TiimoSeedStore.seedIfNeeded(in:referenceDate:)` idempotently seeds demo lists, tasks, built-in routines, milestone trophies, calendar feeds, and a default `UserProfile`.

## Local Verification & CI

Run the static Swift verifier and its Python unit tests locally on Linux or macOS:

```bash
python3 -m unittest discover -s scripts/tests -v
python3 scripts/verify_swift.py --root . --strict --audit-branches
```

GitHub Actions (`.github/workflows/ios-ci.yml`) runs two stages:
1. `static-verification` (`ubuntu-latest`): Runs `scripts/tests` and `python3 scripts/verify_swift.py --root . --strict`.
2. `ios-build-and-test` (`macos-15`, Xcode 16.2): Runs `swiftlint lint --strict`, generates `Tiimo.xcodeproj` via `xcodegen generate --spec project.yml`, boots an iOS 18 Simulator, and runs `xcodebuild test -project Tiimo.xcodeproj -scheme TiimoApp`.
