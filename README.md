# Neblii

Native iOS 18.0 SwiftUI, SwiftData, WidgetKit, ActivityKit, and AppIntents implementation of Neblii's visual daily planner covering all 34 UILand user flows, built with Swift 6 strict concurrency (`SWIFT_STRICT_CONCURRENCY: complete`).

## Architecture Overview

- **Targets (`project.yml`)**:
  - `NebliiApp`: Main iOS application (`com.neblii.app`) targeting iOS 18.0 with Swift 6 strict concurrency.
  - `NebliiWidgets`: WidgetKit + ActivityKit extension (`com.neblii.app.widgets`) sharing `NebliiFocusActivityAttributes` and App Group `group.com.neblii.shared`.
  - `NebliiAppTests`: Unit and integration XCTest bundle hosted by `NebliiApp`.
- **Root Integration Wiring (`NebliiApp/App/` & `NebliiApp/RootWiring/`)**:
  - `NebliiApp.swift`: Safe `ModelContainer` initialization with persistent-to-in-memory fallback and non-crashing recovery UI (`NebliiContainerRecoveryView`).
  - `NebliiRootCoordinator.swift`: `@Observable @MainActor` coordinator managing idempotent `NebliiSeedStore` bootstrapping, onboarding gating, Focus handoff, mood/trophy updates, account deletion reset, WidgetKit snapshot sync, and extended `neblii://` deep-link resolution (`NebliiRootDeepLinkResolver`).
  - `NebliiRootContainerView.swift`: Mounts `NavigationStack`, `NebliiTabShellView` (To-do, Today, Focus, Progress), `.navigationDestination(for: AppRoute.self)`, `.sheet(item:)`, Widget Guide sheet, Learn Hub sheet, onboarding `.fullScreenCover`, `.preferredColorScheme`, and `.onOpenURL`.
  - `NebliiRouteDestinationView.swift` & `NebliiSheetDestinationView.swift`: Route all 10 `AppRoute` cases and all 5 `AppSheet` cases to production views with graceful missing-entity fallbacks.
- **Design System & Accessibility (`NebliiApp/DesignSystem/`)**:
  - Adaptive daylight and dark palette (`NebliiColor`), pastel category badges (`NebliiBadgeColor`), New York serif + SF Pro Dynamic Type tokens (`NebliiTypography`), spacing/radius scales (`NebliiSpacing`, `NebliiRadius`).
  - Reusable components: `NebliiPrimaryButton`, `NebliiSecondaryButton`, `NebliiIconBadge`, `NebliiSectionPillHeader`, `NebliiProgressTrack`, `NebliiOrbMascotView`, `SlideToUnlockBar`, `.nebliiCardStyle()`, and `.nebliiGlassSurface()`.
  - Minimum 44×44pt touch targets, VoiceOver labels/hints/values, `@Environment(\.accessibilityReduceMotion)`, and `@Environment(\.accessibilityReduceTransparency)` solid-surface fallbacks across every translucent/glass view.

## All 34 UILand User Flows Mapped to Source

| # | User Flow | Primary Source Files |
|---|-----------|----------------------|
| 1 | Editorial Welcome Onboarding | `NebliiApp/Features/Onboarding/OnboardingFlowView.swift`, `OnboardingStepViews.swift` |
| 2 | Planning Style Personalization | `NebliiApp/Features/Onboarding/OnboardingModels.swift`, `OnboardingStepViews.swift` |
| 3 | Starter Routine Chips & Recommendations | `NebliiApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingStepViews.swift` |
| 4 | Notification Permission Prompt | `NebliiApp/Features/Onboarding/OnboardingViewModel.swift`, `OnboardingFlowView.swift` |
| 5 | First Ignition Milestone Slide-to-Unlock | `NebliiApp/DesignSystem/SlideToUnlockBar.swift`, `NebliiApp/Features/Onboarding/OnboardingStepViews.swift` |
| 6 | Sign in with Apple | `NebliiApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 7 | Email Sign-In, Guest Flow & Account Deletion | `NebliiApp/Features/Auth/AuthAccountView.swift`, `AuthViewModel.swift` |
| 8 | Floating Liquid Glass 4-Tab Shell & AI Orb Dock | `NebliiApp/Navigation/NebliiTabShellView.swift`, `AppTab.swift`, `AppRouter.swift` |
| 9 | Today Visual Timeline & Collapsible Sections | `NebliiApp/Features/Today/TodayPlannerView.swift`, `TodayTaskRowView.swift`, `TodayPlannerViewModel.swift` |
| 10 | Interactive 7-Day Week Strip & Date Switching | `NebliiApp/Features/Today/TodayWeekStripView.swift`, `TodayPlannerHeaderView.swift` |
| 11 | Smart Task Reshuffle & Buffer Repacking | `NebliiApp/Features/Today/TodayReshuffleEngine.swift`, `TodayPlannerViewModel.swift` |
| 12 | Schedule Sheet & Move-to-Tomorrow | `NebliiApp/Features/Today/TodayScheduleSheet.swift`, `TodayPlannerViewModel.swift` |
| 13 | Deep Link Routing (`neblii://`) | `NebliiApp/Navigation/AppRoute.swift`, `NebliiApp/RootWiring/NebliiRootCoordinator.swift` |
| 14 | Anytime To-Do Inbox, Search & Sorting | `NebliiApp/Features/TodoInbox/TodoInboxView.swift`, `TodoOrganizationEngine.swift`, `TodoInboxViewModel.swift` |
| 15 | Custom Task Lists, Pinning & Category Chips | `NebliiApp/Features/TodoInbox/TodoInboxShelfViews.swift`, `TodoListEditorSheet.swift` |
| 16 | Task Detail Editor, Subtasks & Undo Deletion | `NebliiApp/Features/TodoInbox/TodoTaskDetailView.swift`, `TodoTaskDetailSections.swift`, `TodoTaskRowCard.swift` |
| 17 | Visual Task Composer (Create & Edit) | `NebliiApp/Features/TaskComposer/TaskComposerView.swift`, `TaskComposerViewModel.swift`, `TaskComposerComponents.swift`, `TaskComposerDetailCards.swift` |
| 18 | Voice-to-Task Capture | `NebliiApp/Features/TaskComposer/TaskVoiceCaptureClient.swift`, `TaskComposerViewModel.swift` |
| 19 | Smart Subtask Breakdown Suggestions | `NebliiApp/Features/TaskComposer/TaskBreakdownEngine.swift` |
| 20 | Visual Focus Ring Timer & Presets | `NebliiApp/Features/FocusTimer/FocusTimerView.swift`, `FocusRingView.swift`, `FocusPresetSheet.swift`, `FocusTimerEngine.swift` |
| 21 | Ambient Soundscape Picker | `NebliiApp/Features/FocusTimer/FocusSoundscapeSheet.swift`, `FocusSoundscapeService.swift` |
| 22 | Focus Session Completion Summary | `NebliiApp/Features/FocusTimer/FocusCompletionView.swift`, `FocusTimerViewModel.swift` |
| 23 | Cosmic AI Companion & Brain-Dump Proposals | `NebliiApp/Features/AICompanion/AICompanionView.swift`, `AICompanionPlannerEngine.swift`, `AICompanionViewModel.swift`, `AICompanionProposalCard.swift`, `AICompanionMessageRow.swift`, `AICompanionInputBar.swift` |
| 24 | Progress Dashboard, Streaks & Weekly Bars | `NebliiApp/Features/Progress/ProgressHubView.swift`, `ProgressAnalyticsEngine.swift`, `ProgressInsightCards.swift` |
| 25 | Mood & Energy Check-In Sheet | `NebliiApp/Features/Progress/ProgressMoodSheetView.swift`, `ProgressViewModel.swift` |
| 26 | Milestone Trophy Gallery & Slide-to-Unlock | `NebliiApp/Features/Progress/ProgressTrophyUnlockSheet.swift`, `ProgressTrophyOrbView.swift`, `ProgressGallerySections.swift` |
| 27 | Routines Library, Detail & Custom Routine Editor | `NebliiApp/Features/Routines/RoutinesLibraryView.swift`, `RoutineDetailView.swift`, `RoutineEditorView.swift`, `RoutinesCatalogEngine.swift`, `RoutinesCatalogData.swift`, `RoutinesViewModel.swift` |
| 28 | Learn Hub Micro-Guides & Read Progress | `NebliiApp/Features/Learn/LearnHubView.swift`, `LearnCatalog.swift` |
| 29 | Calendar Sync (Apple, Google & Custom Feeds) | `NebliiApp/Features/Calendars/CalendarSettingsView.swift`, `CalendarSyncEngine.swift`, `CalendarProviderClients.swift`, `CalendarsViewModel.swift`, `CalendarsViewModelSync.swift`, `AddCalendarSheet.swift`, `GoogleCalendarConnectSheet.swift` |
| 30 | Neblii Pro StoreKit 2 Paywall & Restore | `NebliiApp/Features/Paywall/PaywallView.swift`, `PaywallViewModel.swift`, `PaywallPlanCards.swift`, `StoreKitPurchaseClient.swift` |
| 31 | Interactive Add-a-Widget & Live Activity Guide | `NebliiApp/SystemIntegrations/WidgetGalleryGuideView.swift`, `WidgetGalleryPreviewCards.swift`, `NebliiLiveActivityManager.swift` |
| 32 | App Settings, Preferences, Export JSON & Reset | `NebliiApp/Features/Settings/AppSettingsView.swift`, `SettingsViewModel.swift`, `SettingsPreferencesCard.swift`, `SettingsSectionCards.swift` |
| 33 | Privacy, Terms, Data Safety & Licenses | `NebliiApp/Features/Settings/LegalPrivacyView.swift`, `SettingsModels.swift` |
| 34 | Desktop Web Companion Pairing | `NebliiApp/Features/Settings/DesktopCompanionView.swift`, `SettingsModels.swift` |

## Supported Deep Links (`neblii://`)

- Tabs: `neblii://today`, `neblii://todo`, `neblii://focus`, `neblii://progress`
- Modals & Sheets: `neblii://ai`, `neblii://widgets`, `neblii://learn`, `neblii://onboarding`
- Stack Routes: `neblii://settings`, `neblii://paywall`, `neblii://calendars`, `neblii://routines`, `neblii://desktop`, `neblii://legal`, `neblii://account`
- Entity Routes: `neblii://task/<uuid>`, `neblii://routine/<uuid>`, `neblii://lesson/<uuid>`

## WidgetKit, Live Activities & AppIntents

- **App Group Container (`NebliiApp/Persistence/NebliiPersistence.swift`)**: `NebliiSharedDefaults` stores `WidgetTaskSnapshot` arrays and `FocusActivitySnapshot` state under `group.com.neblii.shared`.
- **Home & Lock Screen Widgets (`NebliiWidgets/NebliiTodayWidget.swift`, `NebliiWidgetStore.swift`)**: Supports `.systemSmall`, `.systemMedium`, `.accessoryCircular`, and `.accessoryRectangular` families with interactive task completion via `ToggleWidgetTaskIntent`.
- **Focus Live Activity (`NebliiWidgets/NebliiFocusLiveActivity.swift`, `NebliiFocusActivityAttributes.swift`, `NebliiLiveActivityManager.swift`)**: Dynamic Island (expanded, compact, minimal) and Lock Screen / StandBy countdown timer synced from `NebliiLiveActivityManager`.
- **Siri & Shortcuts (`NebliiApp/SystemIntegrations/NebliiAppIntents.swift`)**: `NebliiCompleteNextTaskIntent`, `NebliiStartQuickFocusIntent`, `NebliiOpenTodayIntent`, and `NebliiAppShortcuts`, backed by `NebliiWidgetIntentEngine`.

## SwiftData Schema

`NebliiModelContainerFactory` (`NebliiApp/Persistence/NebliiPersistence.swift`) registers 10 `@Model` entities:

- `NebliiTask` & `SubTask` (`NebliiApp/Models/NebliiTask.swift`)
- `TaskList` (`NebliiApp/Models/TaskList.swift`)
- `RoutineTemplate` & `RoutineStep` (`NebliiApp/Models/RoutineModels.swift`)
- `FocusSessionRecord`, `MoodReflection` & `TrophyRecord` (`NebliiApp/Models/ProgressModels.swift`)
- `CalendarConnection` & `UserProfile` (`NebliiApp/Models/AccountAndCalendarModels.swift`)

`NebliiSeedStore.seedIfNeeded(in:referenceDate:)` idempotently seeds demo lists, tasks, built-in routines, milestone trophies, calendar feeds, and a default `UserProfile`.

## Local Verification & CI

Run the static Swift verifier and its Python unit tests locally on Linux or macOS:

```bash
python3 -m unittest discover -s scripts/tests -v
python3 scripts/verify_swift.py --root . --strict --audit-branches
```

GitHub Actions (`.github/workflows/ios-ci.yml`) runs two stages:
1. `static-verification` (`ubuntu-latest`): Runs `scripts/tests` and `python3 scripts/verify_swift.py --root . --strict`.
2. `ios-build-and-test` (`macos-15`, Xcode 16.2): Runs `swiftlint lint --strict`, generates `Neblii.xcodeproj` via `xcodegen generate --spec project.yml`, boots an iOS 18 Simulator, and runs `xcodebuild test -project Neblii.xcodeproj -scheme NebliiApp`.
