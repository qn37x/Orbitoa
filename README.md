# Livii

Native iOS 18.0 SwiftUI, SwiftData, WidgetKit, ActivityKit, and AppIntents implementation of Livii's visual daily planner covering all 34 UILand user flows, built with Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY: complete`).

## Architecture Overview

- **Targets (`project.yml`)**:
  - `LiviiApp`: Main iOS application (`com.livii.app`) targeting iOS 18.0 with Swift 6 strict concurrency.
  - `LiviiWidgets`: WidgetKit + ActivityKit extension (`com.livii.app.widgets`) sharing `LiviiFocusActivityAttributes` and App Group `group.com.livii.shared`.
  - `LiviiAppTests`: Unit and integration XCTest bundle hosted by `LiviiApp`.
- **Root Integration Wiring (`LiviiApp/App/` & `LiviiApp/RootWiring/`)**:
  - `LiviiApp.swift`: Safe `ModelContainer` initialization with persistent-to-in-memory fallback and non-crashing recovery UI (`LiviiContainerRecoveryView`).
  - `LiviiRootCoordinator.swift`: `@Observable @MainActor` coordinator managing idempotent `LiviiSeedStore` bootstrapping, onboarding gating, Focus handoff, mood/trophy updates, account deletion reset, WidgetKit snapshot sync, and extended `livii://` deep-link resolution (`LiviiRootDeepLinkResolver`).
  - `LiviiRootContainerView.swift`: Mounts `NavigationStack`, `LiviiTabShellView` (To-do, Today, Focus, Progress), `.navigationDestination(for: AppRoute.self)`, `.sheet(item:)`, Widget Guide sheet, Learn Hub sheet, onboarding `.fullScreenCover`, `.preferredColorScheme`, and `.onOpenURL`.
  - `LiviiRouteDestinationView.swift` & `LiviiSheetDestinationView.swift`: Route all 10 `AppRoute` cases and all 5 `AppSheet` cases to production views with graceful missing-entity fallbacks.
- **Design System & Accessibility (`LiviiApp/DesignSystem/`)**:
  - Adaptive daylight and dark palette (`LiviiColor`), pastel category badges (`LiviiBadgeColor`), New York serif + SF Pro Dynamic Type tokens (`LiviiTypography`), spacing/radius scales (`LiviiSpacing`, `LiviiRadius`).
  - Reusable components: `LiviiPrimaryButton`, `LiviiSecondaryButton`, `LiviiIconBadge`, `LiviiSectionPillHeader`, `LiviiProgressTrack`, `LiviiOrbMascotView`, `SlideToUnlockBar`, `.liviiCardStyle()`, and `.liviiGlassSurface()`.
  - Minimum 44×44pt touch targets, VoiceOver labels/hints/values, `@Environment(\.accessibilityReduceMotion)`, and `@Environment(\.accessibilityReduceTransparency)` solid-surface fallbacks across every translucent/glass view.

## All 34 UILand User Flows Mapped to Source

| # | User Flow | Primary Source Files |
|---|-----------|----------------------|
| 1 | Editorial Welcome Onboarding | `LiviiApp/Features/Onboarding/OnboardingFlowView.swift`, `OnboardingStepViews.swift` |
| 2 | Planning Style Personalization | `LiviiApp/Features/Onboarding/OnboardingModels.swift`, `OnboardingStepViews.swift` |
| 3 | Starter Routine Chips & Recommendations | `LiviiApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingStepViews.swift` |
| 4 | Notification Permission Prompt | `LiviiApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingFlowView.swift` |
| 5 | First Ignition Milestone Slide-to-Unlock | `LiviiApp/DesignSystem/SlideToUnlockBar.swift`, `LiviiApp/Features/Onboarding/OnboardingStepViews.swift` |
| 6 | Sign in with Apple | `LiviiApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 7 | Email Sign-In, Guest Flow & Account Deletion | `LiviiApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 8 | Floating Liquid Glass 4-Tab Shell & AI Orb Dock | `LiviiApp/Navigation/LiviiTabShellView.swift`, `AppTab.swift`, `AppRouter.swift` |
| 9 | Today Visual Timeline & Collapsible Sections | `LiviiApp/Features/Today/TodayPlannerView.swift`, `TodayTaskRowView.swift`, `TodayPlannerViewModel.swift` |
| 10 | Interactive 7-Day Week Strip & Date Switching | `LiviiApp/Features/Today/TodayWeekStripView.swift`, `TodayPlannerHeaderView.swift` |
| 11 | Smart Task Reshuffle & Buffer Repacking | `LiviiApp/Features/Today/TodayReshuffleEngine.swift`, `TodayPlannerViewModel.swift` |
| 12 | Schedule Sheet & Move-to-Tomorrow | `LiviiApp/Features/Today/TodayScheduleSheet.swift`, `TodayPlannerViewModel.swift` |
| 13 | Deep Link Routing (`livii://`) | `LiviiApp/Navigation/AppRoute.swift`, `LiviiApp/RootWiring/LiviiRootCoordinator.swift` |
| 14 | Anytime To-Do Inbox, Search & Sorting | `LiviiApp/Features/TodoInbox/TodoInboxView.swift`, `TodoOrganizationEngine.swift`, `TodoInboxViewModel.swift` |
| 15 | Custom Task Lists, Pinning & Category Chips | `LiviiApp/Features/TodoInbox/TodoInboxShelfViews.swift`, `TodoListEditorSheet.swift` |
| 16 | Task Detail Editor, Subtasks & Undo Deletion | `LiviiApp/Features/TodoInbox/TodoTaskDetailView.swift`, `TodoTaskDetailSections.swift`, `TodoTaskRowCard.swift` |
| 17 | Visual Task Composer (Create & Edit) | `LiviiApp/Features/TaskComposer/TaskComposerView.swift`, `TaskComposerViewModel.swift`, `TaskComposerComponents.swift`, `TaskComposerDetailCards.swift` |
| 18 | Voice-to-Task Capture | `LiviiApp/Features/TaskComposer/TaskVoiceCaptureClient.swift`, `TaskComposerViewModel.swift` |
| 19 | Smart Subtask Breakdown Suggestions | `LiviiApp/Features/TaskComposer/TaskBreakdownEngine.swift` |
| 20 | Visual Focus Ring Timer & Presets | `LiviiApp/Features/FocusTimer/FocusTimerView.swift`, `FocusRingView.swift`, `FocusPresetSheet.swift`, `FocusTimerEngine.swift` |
| 21 | Ambient Soundscape Picker | `LiviiApp/Features/FocusTimer/FocusSoundscapeSheet.swift`, `FocusSoundscapeService.swift` |
| 22 | Focus Session Completion Summary | `LiviiApp/Features/FocusTimer/FocusCompletionView.swift`, `FocusTimerViewModel.swift` |
| 23 | Cosmic AI Companion & Brain-Dump Proposals | `LiviiApp/Features/AICompanion/AICompanionView.swift`, `AICompanionPlannerEngine.swift`, `AICompanionViewModel.swift`, `AICompanionProposalCard.swift`, `AICompanionMessageRow.swift`, `AICompanionInputBar.swift` |
| 24 | Progress Dashboard, Streaks & Weekly Bars | `LiviiApp/Features/Progress/ProgressHubView.swift`, `ProgressAnalyticsEngine.swift`, `ProgressInsightCards.swift` |
| 25 | Mood & Energy Check-In Sheet | `LiviiApp/Features/Progress/ProgressMoodSheetView.swift`, `ProgressViewModel.swift` |
| 26 | Milestone Trophy Gallery & Slide-to-Unlock | `LiviiApp/Features/Progress/ProgressTrophyUnlockSheet.swift`, `ProgressTrophyOrbView.swift`, `ProgressGallerySections.swift` |
| 27 | Routines Library, Detail & Custom Routine Editor | `LiviiApp/Features/Routines/RoutinesLibraryView.swift`, `RoutineDetailView.swift`, `RoutineEditorView.swift`, `RoutinesCatalogEngine.swift`, `RoutinesCatalogData.swift`, `RoutinesViewModel.swift` |
| 28 | Learn Hub Micro-Guides & Read Progress | `LiviiApp/Features/Learn/LearnHubView.swift`, `LearnCatalog.swift` |
| 29 | Calendar Sync (Apple, Google & Custom Feeds) | `LiviiApp/Features/Calendars/CalendarSettingsView.swift`, `CalendarSyncEngine.swift`, `CalendarProviderClients.swift`, `CalendarsViewModel.swift`, `CalendarsViewModelSync.swift`, `AddCalendarSheet.swift`, `GoogleCalendarConnectSheet.swift` |
| 30 | Livii Pro StoreKit 2 Paywall & Restore | `LiviiApp/Features/Paywall/PaywallView.swift`, `PaywallViewModel.swift`, `PaywallPlanCards.swift`, `StoreKitPurchaseClient.swift` |
| 31 | Interactive Add-a-Widget & Live Activity Guide | `LiviiApp/SystemIntegrations/WidgetGalleryGuideView.swift`, `WidgetGalleryPreviewCards.swift`, `LiviiLiveActivityManager.swift` |
| 32 | App Settings, Preferences, Export JSON & Reset | `LiviiApp/Features/Settings/AppSettingsView.swift`, `SettingsViewModel.swift`, `SettingsPreferencesCard.swift`, `SettingsSectionCards.swift` |
| 33 | Privacy, Terms, Data Safety & Licenses | `LiviiApp/Features/Settings/LegalPrivacyView.swift`, `SettingsModels.swift` |
| 34 | Desktop Web Companion Pairing | `LiviiApp/Features/Settings/DesktopCompanionView.swift`, `SettingsModels.swift` |

## Supported Deep Links (`livii://`)

- Tabs: `livii://today`, `livii://todo`, `livii://focus`, `livii://progress`
- Modals & Sheets: `livii://ai`, `livii://widgets`, `livii://learn`, `livii://onboarding`
- Stack Routes: `livii://settings`, `livii://paywall`, `livii://calendars`, `livii://routines`, `livii://desktop`, `livii://legal`, `livii://account`
- Entity Routes: `livii://task/<uuid>`, `livii://routine/<uuid>`, `livii://lesson/<uuid>`

## WidgetKit, Live Activities & AppIntents

- **App Group Container (`LiviiApp/Persistence/LiviiPersistence.swift`)**: `LiviiSharedDefaults` stores `WidgetTaskSnapshot` arrays and `FocusActivitySnapshot` state under `group.com.livii.shared`.
- **Home & Lock Screen Widgets (`LiviiWidgets/LiviiTodayWidget.swift`, `LiviiWidgetStore.swift`)**: Supports `.systemSmall`, `.systemMedium`, `.accessoryCircular`, and `.accessoryRectangular` families with interactive task completion via `ToggleWidgetTaskIntent`.
- **Focus Live Activity (`LiviiWidgets/LiviiFocusLiveActivity.swift`, `LiviiFocusActivityAttributes.swift`, `LiviiLiveActivityManager.swift`)**: Dynamic Island (expanded, compact, minimal) and Lock Screen / StandBy countdown timer synced from `LiviiLiveActivityManager`.
- **Siri & Shortcuts (`LiviiApp/SystemIntegrations/LiviiAppIntents.swift`)**: `LiviiCompleteNextTaskIntent`, `LiviiStartQuickFocusIntent`, `LiviiOpenTodayIntent`, and `LiviiAppShortcuts`, backed by `LiviiWidgetIntentEngine`.

## SwiftData Schema

`LiviiModelContainerFactory` (`LiviiApp/Persistence/LiviiPersistence.swift`) registers 10 `@Model` entities:

- `LiviiTask` & `SubTask` (`LiviiApp/Models/LiviiTask.swift`)
- `TaskList` (`LiviiApp/Models/TaskList.swift`)
- `RoutineTemplate` & `RoutineStep` (`LiviiApp/Models/RoutineModels.swift`)
- `FocusSessionRecord`, `MoodReflection` & `TrophyRecord` (`LiviiApp/Models/ProgressModels.swift`)
- `CalendarConnection` & `UserProfile` (`LiviiApp/Models/AccountAndCalendarModels.swift`)

`LiviiSeedStore.seedIfNeeded(in:referenceDate:)` idempotently seeds demo lists, tasks, built-in routines, milestone trophies, calendar feeds, and a default `UserProfile`.

## Local Verification & CI

Run the static Swift verifier and its Python unit tests locally on Linux or macOS:

```bash
python3 -m unittest discover -s scripts/tests -v
python3 scripts/verify_swift.py --root . --strict --audit-branches
```

GitHub Actions (`.github/workflows/ios-ci.yml`) runs two stages:
1. `static-verification` (`ubuntu-latest`): Runs `scripts/tests` and `python3 scripts/verify_swift.py --root . --strict`.
2. `ios-build-and-test` (`macos-15`, Xcode 16.2): Runs `swiftlint lint --strict`, generates `Livii.xcodeproj` via `xcodegen generate --spec project.yml`, boots an iOS 18 Simulator, and runs `xcodebuild test -project Livii.xcodeproj -scheme LiviiApp`.
