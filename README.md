# Orbitoa

Native iOS 18.0 SwiftUI, SwiftData, WidgetKit, ActivityKit, and AppIntents implementation of Orbitoa's visual daily planner covering all 34 UILand user flows, built with Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY: complete`).

## Architecture Overview

- **Targets (`project.yml`)**:
  - `OrbitoaApp`: Main iOS application (`com.orbitoa.app`) targeting iOS 18.0 with Swift 6 strict concurrency.
  - `OrbitoaWidgets`: WidgetKit + ActivityKit extension (`com.orbitoa.app.widgets`) sharing `OrbitoaFocusActivityAttributes` and App Group `group.com.orbitoa.shared`.
  - `OrbitoaAppTests`: Unit and integration XCTest bundle hosted by `OrbitoaApp`.
- **Root Integration Wiring (`OrbitoaApp/App/` & `OrbitoaApp/RootWiring/`)**:
  - `OrbitoaApp.swift`: Safe `ModelContainer` initialization with persistent-to-in-memory fallback and non-crashing recovery UI (`OrbitoaContainerRecoveryView`).
  - `OrbitoaRootCoordinator.swift`: `@Observable @MainActor` coordinator managing idempotent `OrbitoaSeedStore` bootstrapping, onboarding gating, Focus handoff, mood/trophy updates, account deletion reset, WidgetKit snapshot sync, and extended `orbitoa://` deep-link resolution (`OrbitoaRootDeepLinkResolver`).
  - `OrbitoaRootContainerView.swift`: Mounts `NavigationStack`, `OrbitoaTabShellView` (To-do, Today, Focus, Progress), `.navigationDestination(for: AppRoute.self)`, `.sheet(item:)`, Widget Guide sheet, Learn Hub sheet, onboarding `.fullScreenCover`, `.preferredColorScheme`, and `.onOpenURL`.
  - `OrbitoaRouteDestinationView.swift` & `OrbitoaSheetDestinationView.swift`: Route all 10 `AppRoute` cases and all 5 `AppSheet` cases to production views with graceful missing-entity fallbacks.
- **Design System & Accessibility (`OrbitoaApp/DesignSystem/`)**:
  - Adaptive daylight and dark palette (`OrbitoaColor`), pastel category badges (`OrbitoaBadgeColor`), New York serif + SF Pro Dynamic Type tokens (`OrbitoaTypography`), spacing/radius scales (`OrbitoaSpacing`, `OrbitoaRadius`).
  - Reusable components: `OrbitoaPrimaryButton`, `OrbitoaSecondaryButton`, `OrbitoaIconBadge`, `OrbitoaSectionPillHeader`, `OrbitoaProgressTrack`, `OrbitoaOrbMascotView`, `SlideToUnlockBar`, `.orbitoaCardStyle()`, and `.orbitoaGlassSurface()`.
  - Minimum 44×44pt touch targets, VoiceOver labels/hints/values, `@Environment(\.accessibilityReduceMotion)`, and `@Environment(\.accessibilityReduceTransparency)` solid-surface fallbacks across every translucent/glass view.

## All 34 UILand User Flows Mapped to Source

| # | User Flow | Primary Source Files |
|---|-----------|----------------------|
| 1 | Editorial Welcome Onboarding | `OrbitoaApp/Features/Onboarding/OnboardingFlowView.swift`, `OnboardingStepViews.swift` |
| 2 | Planning Style Personalization | `OrbitoaApp/Features/Onboarding/OnboardingModels.swift`, `OnboardingStepViews.swift` |
| 3 | Starter Routine Chips & Recommendations | `OrbitoaApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingStepViews.swift` |
| 4 | Notification Permission Prompt | `OrbitoaApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingFlowView.swift` |
| 5 | First Ignition Milestone Slide-to-Unlock | `OrbitoaApp/DesignSystem/SlideToUnlockBar.swift`, `OrbitoaApp/Features/Onboarding/OnboardingStepViews.swift` |
| 6 | Sign in with Apple | `OrbitoaApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 7 | Email Sign-In, Guest Flow & Account Deletion | `OrbitoaApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 8 | Floating Liquid Glass 4-Tab Shell & AI Orb Dock | `OrbitoaApp/Navigation/OrbitoaTabShellView.swift`, `AppTab.swift`, `AppRouter.swift` |
| 9 | Today Visual Timeline & Collapsible Sections | `OrbitoaApp/Features/Today/TodayPlannerView.swift`, `TodayTaskRowView.swift`, `TodayPlannerViewModel.swift` |
| 10 | Interactive 7-Day Week Strip & Date Switching | `OrbitoaApp/Features/Today/TodayWeekStripView.swift`, `TodayPlannerHeaderView.swift` |
| 11 | Smart Task Reshuffle & Buffer Repacking | `OrbitoaApp/Features/Today/TodayReshuffleEngine.swift`, `TodayPlannerViewModel.swift` |
| 12 | Schedule Sheet & Move-to-Tomorrow | `OrbitoaApp/Features/Today/TodayScheduleSheet.swift`, `TodayPlannerViewModel.swift` |
| 13 | Deep Link Routing (`orbitoa://`) | `OrbitoaApp/Navigation/AppRoute.swift`, `OrbitoaApp/RootWiring/OrbitoaRootCoordinator.swift` |
| 14 | Anytime To-Do Inbox, Search & Sorting | `OrbitoaApp/Features/TodoInbox/TodoInboxView.swift`, `TodoOrganizationEngine.swift`, `TodoInboxViewModel.swift` |
| 15 | Custom Task Lists, Pinning & Category Chips | `OrbitoaApp/Features/TodoInbox/TodoInboxShelfViews.swift`, `TodoListEditorSheet.swift` |
| 16 | Task Detail Editor, Subtasks & Undo Deletion | `OrbitoaApp/Features/TodoInbox/TodoTaskDetailView.swift`, `TodoTaskDetailSections.swift`, `TodoTaskRowCard.swift` |
| 17 | Visual Task Composer (Create & Edit) | `OrbitoaApp/Features/TaskComposer/TaskComposerView.swift`, `TaskComposerViewModel.swift`, `TaskComposerComponents.swift`, `TaskComposerDetailCards.swift` |
| 18 | Voice-to-Task Capture | `OrbitoaApp/Features/TaskComposer/TaskVoiceCaptureClient.swift`, `TaskComposerViewModel.swift` |
| 19 | Smart Subtask Breakdown Suggestions | `OrbitoaApp/Features/TaskComposer/TaskBreakdownEngine.swift` |
| 20 | Visual Focus Ring Timer & Presets | `OrbitoaApp/Features/FocusTimer/FocusTimerView.swift`, `FocusRingView.swift`, `FocusPresetSheet.swift`, `FocusTimerEngine.swift` |
| 21 | Ambient Soundscape Picker | `OrbitoaApp/Features/FocusTimer/FocusSoundscapeSheet.swift`, `FocusSoundscapeService.swift` |
| 22 | Focus Session Completion Summary | `OrbitoaApp/Features/FocusTimer/FocusCompletionView.swift`, `FocusTimerViewModel.swift` |
| 23 | Cosmic AI Companion & Brain-Dump Proposals | `OrbitoaApp/Features/AICompanion/AICompanionView.swift`, `AICompanionPlannerEngine.swift`, `AICompanionViewModel.swift`, `AICompanionProposalCard.swift`, `AICompanionMessageRow.swift`, `AICompanionInputBar.swift` |
| 24 | Progress Dashboard, Streaks & Weekly Bars | `OrbitoaApp/Features/Progress/ProgressHubView.swift`, `ProgressAnalyticsEngine.swift`, `ProgressInsightCards.swift` |
| 25 | Mood & Energy Check-In Sheet | `OrbitoaApp/Features/Progress/ProgressMoodSheetView.swift`, `ProgressViewModel.swift` |
| 26 | Milestone Trophy Gallery & Slide-to-Unlock | `OrbitoaApp/Features/Progress/ProgressTrophyUnlockSheet.swift`, `ProgressTrophyOrbView.swift`, `ProgressGallerySections.swift` |
| 27 | Routines Library, Detail & Custom Routine Editor | `OrbitoaApp/Features/Routines/RoutinesLibraryView.swift`, `RoutineDetailView.swift`, `RoutineEditorView.swift`, `RoutinesCatalogEngine.swift`, `RoutinesCatalogData.swift`, `RoutinesViewModel.swift` |
| 28 | Learn Hub Micro-Guides & Read Progress | `OrbitoaApp/Features/Learn/LearnHubView.swift`, `LearnCatalog.swift` |
| 29 | Calendar Sync (Apple, Google & Custom Feeds) | `OrbitoaApp/Features/Calendars/CalendarSettingsView.swift`, `CalendarSyncEngine.swift`, `CalendarProviderClients.swift`, `CalendarsViewModel.swift`, `CalendarsViewModelSync.swift`, `AddCalendarSheet.swift`, `GoogleCalendarConnectSheet.swift` |
| 30 | Orbitoa Pro StoreKit 2 Paywall & Restore | `OrbitoaApp/Features/Paywall/PaywallView.swift`, `PaywallViewModel.swift`, `PaywallPlanCards.swift`, `StoreKitPurchaseClient.swift` |
| 31 | Interactive Add-a-Widget & Live Activity Guide | `OrbitoaApp/SystemIntegrations/WidgetGalleryGuideView.swift`, `WidgetGalleryPreviewCards.swift`, `OrbitoaLiveActivityManager.swift` |
| 32 | App Settings, Preferences, Export JSON & Reset | `OrbitoaApp/Features/Settings/AppSettingsView.swift`, `SettingsViewModel.swift`, `SettingsPreferencesCard.swift`, `SettingsSectionCards.swift` |
| 33 | Privacy, Terms, Data Safety & Licenses | `OrbitoaApp/Features/Settings/LegalPrivacyView.swift`, `SettingsModels.swift` |
| 34 | Desktop Web Companion Pairing | `OrbitoaApp/Features/Settings/DesktopCompanionView.swift`, `SettingsModels.swift` |

## Supported Deep Links (`orbitoa://`)

- Tabs: `orbitoa://today`, `orbitoa://todo`, `orbitoa://focus`, `orbitoa://progress`
- Modals & Sheets: `orbitoa://ai`, `orbitoa://widgets`, `orbitoa://learn`, `orbitoa://onboarding`
- Stack Routes: `orbitoa://settings`, `orbitoa://paywall`, `orbitoa://calendars`, `orbitoa://routines`, `orbitoa://desktop`, `orbitoa://legal`, `orbitoa://account`
- Entity Routes: `orbitoa://task/<uuid>`, `orbitoa://routine/<uuid>`, `orbitoa://lesson/<uuid>`

## WidgetKit, Live Activities & AppIntents

- **App Group Container (`OrbitoaApp/Persistence/OrbitoaPersistence.swift`)**: `OrbitoaSharedDefaults` stores `WidgetTaskSnapshot` arrays and `FocusActivitySnapshot` state under `group.com.orbitoa.shared`.
- **Home & Lock Screen Widgets (`OrbitoaWidgets/OrbitoaTodayWidget.swift`, `OrbitoaWidgetStore.swift`)**: Supports `.systemSmall`, `.systemMedium`, `.accessoryCircular`, and `.accessoryRectangular` families with interactive task completion via `ToggleWidgetTaskIntent`.
- **Focus Live Activity (`OrbitoaWidgets/OrbitoaFocusLiveActivity.swift`, `OrbitoaFocusActivityAttributes.swift`, `OrbitoaLiveActivityManager.swift`)**: Dynamic Island (expanded, compact, minimal) and Lock Screen / StandBy countdown timer synced from `OrbitoaLiveActivityManager`.
- **Siri & Shortcuts (`OrbitoaApp/SystemIntegrations/OrbitoaAppIntents.swift`)**: `OrbitoaCompleteNextTaskIntent`, `OrbitoaStartQuickFocusIntent`, `OrbitoaOpenTodayIntent`, and `OrbitoaAppShortcuts`, backed by `OrbitoaWidgetIntentEngine`.

## SwiftData Schema

`OrbitoaModelContainerFactory` (`OrbitoaApp/Persistence/OrbitoaPersistence.swift`) registers 10 `@Model` entities:

- `OrbitoaTask` & `SubTask` (`OrbitoaApp/Models/OrbitoaTask.swift`)
- `TaskList` (`OrbitoaApp/Models/TaskList.swift`)
- `RoutineTemplate` & `RoutineStep` (`OrbitoaApp/Models/RoutineModels.swift`)
- `FocusSessionRecord`, `MoodReflection` & `TrophyRecord` (`OrbitoaApp/Models/ProgressModels.swift`)
- `CalendarConnection` & `UserProfile` (`OrbitoaApp/Models/AccountAndCalendarModels.swift`)

`OrbitoaSeedStore.seedIfNeeded(in:referenceDate:)` idempotently seeds demo lists, tasks, built-in routines, milestone trophies, calendar feeds, and a default `UserProfile`.

## Local Verification & CI

Run the static Swift verifier and its Python unit tests locally on Linux or macOS:

```bash
python3 -m unittest discover -s scripts/tests -v
python3 scripts/verify_swift.py --root . --strict --audit-branches
```

GitHub Actions (`.github/workflows/ios-ci.yml`) runs two stages:
1. `static-verification` (`ubuntu-latest`): Runs `scripts/tests` and `python3 scripts/verify_swift.py --root . --strict`.
2. `ios-build-and-test` (`macos-15`, Xcode 16.2): Runs `swiftlint lint --strict`, generates `Orbitoa.xcodeproj` via `xcodegen generate --spec project.yml`, boots an iOS 18 Simulator, and runs `xcodebuild test -project Orbitoa.xcodeproj -scheme OrbitoaApp`.
