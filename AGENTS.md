# Yolloa Contributor & Agent Guide

Guidance for contributors and coding agents working in the **Yolloa** iOS repository.

## 1. Project Overview & Targets

Yolloa is a native iOS 18.0 visual daily planner built with Swift 6 strict concurrency (`SWIFT_VERSION: "6.0"`, `SWIFT_STRICT_CONCURRENCY: complete`, Xcode 16.2) using SwiftUI, SwiftData, WidgetKit, ActivityKit, AppIntents, and on-device Gemma inference via `LiteRTLM` (`https://github.com/google-ai-edge/LiteRT-LM`, `from: 0.20.1`).

- **`Yolloa`** (`project.yml` / `Package.swift`): XcodeGen project specification and SwiftPM package manifest.
- **`YolloaApp`** (`com.yolloa.app`): Main iOS application target (iOS 18.0+, iPhone & iPad) embedding `YolloaWidgets` and `LiteRTLM`.
- **`YolloaWidgets`** (`com.yolloa.app.widgets`): WidgetKit & ActivityKit app extension (`APPLICATION_EXTENSION_API_ONLY: YES`), sharing `YolloaApp/SystemIntegrations/YolloaFocusActivityAttributes.swift`.
- **`YolloaAppTests`** (`com.yolloa.app.tests`): Unit and integration `XCTest` bundle hosted by `YolloaApp`.
- **`YolloaDesignSystem`**: SwiftPM library product in `Package.swift` backed by `YolloaApp/DesignSystem`.
- **`YolloaApp-unsigned.ipa`**: Unsigned Release IPA packaged from `YolloaApp.xcarchive` for sideloading.

## 2. Naming & Branding Rules

Exclusively use canonical Yolloa identifiers across code, docs, tests, plists, entitlements, and commit messages:

- Targets & packages: `Yolloa`, `YolloaApp`, `YolloaWidgets`, `YolloaAppTests`, `YolloaDesignSystem`
- App Group identifier: `group.com.yolloa.shared`
- Deep-link URL scheme: `yolloa://`
- Unsigned build artifact: `YolloaApp-unsigned.ipa`

Never introduce any legacy or alternate app names.

## 3. Repository Layout

- `YolloaApp/`
  - `App/` — `@main` entry point (`YolloaApp.swift`), `Info.plist`, `YolloaApp.entitlements`
  - `DesignSystem/` — Theme colors, typography, tokens, reusable UI components (`YolloaDesignSystem`)
  - `Features/` — Feature modules: `AICompanion`, `Auth`, `Calendars`, `FocusTimer`, `Learn`, `Onboarding`, `Paywall`, `Progress`, `Routines`, `Settings`, `TaskComposer`, `Today`, `TodoInbox`
  - `Models/` — 10 SwiftData `@Model` entities and shared enums
  - `Navigation/` — `AppTab`, `AppRoute`, `AppRouter`, `YolloaTabShellView`
  - `Persistence/` — `YolloaPersistence.swift` (`YolloaAppGroup`, `WidgetTaskSnapshot`, `FocusActivitySnapshot`, `YolloaSharedDefaults`, `YolloaSeedStore`) and `YolloaModelContainerFactory.swift` (`YolloaModelStorageTier`, `YolloaModelContainerFactory`)
  - `RootWiring/` — `YolloaRootCoordinator`, `YolloaRootContainerView`, `YolloaRouteDestinationView`, `YolloaSheetDestinationView`
  - `Services/OnDeviceAI/` — On-device Gemma integration using `LiteRTLM` (`GemmaAudioRecorder`, `GemmaCompanionService`, `GemmaImagePreprocessor`, `GemmaPlannerEngine`, `GemmaTaskStoreBridge`, `GemmaTaskTools`, `ModelDownloadManager`)
  - `SystemIntegrations/` — `YolloaAppIntents`, `YolloaFocusActivityAttributes`, `YolloaLiveActivityManager`, `WidgetGalleryGuideView`, `WidgetGalleryPreviewCards`
- `YolloaWidgets/` — Home/Lock Screen widgets, Focus Live Activity, `YolloaWidgetStore`, `Info.plist`, `YolloaWidgets.entitlements`
- `YolloaAppTests/` — XCTest suites organized by feature and integration boundary
- `scripts/` — Static Swift verifier (`verify_swift.py`) and Python unit tests (`scripts/tests/`)
- `.github/workflows/` — `ios-ci.yml` and `build-unsigned-ipa.yml`

## 4. Critical Swift 6, SwiftData & Sideloading Invariants

### Swift 6.1.2 SILGen Safety
- Never instantiate `@MainActor` types or `actor`s directly as default parameter values in `init` or `func` signatures (causes Swift 6.1.2 SILGen crashes).
- Always declare `param: ServiceType? = nil` and resolve `param ?? ServiceType()` inside the initializer/function body. Enforced automatically by `scripts/verify_swift.py`.

### Entitlement-Safe Persistence & Sideloading
- Unsigned IPAs sideloaded with free Apple IDs have their bundle ID rewritten and custom App Group / CloudKit entitlements stripped. Never assume `group.com.yolloa.shared` or CloudKit is available at runtime.
- Always probe `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` before attempting an App Group store URL.
- Explicitly pass `cloudKitDatabase: .none` (and `groupContainer: .none` for in-memory configurations) to `ModelConfiguration`.
- Maintain the 3-tier `YolloaModelContainerFactory` fallback chain:
  1. App Group container URL (when accessible)
  2. Local `Application Support/Yolloa/Yolloa.store`
  3. In-memory fallback (`isStoredInMemoryOnly: true`)
- In `YolloaSharedDefaults` and `YolloaWidgetStore`, check `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` before opening the shared App Group `UserDefaults` suite (`group.com.yolloa.shared`), falling back cleanly to `UserDefaults.standard`.

### Accessibility, SwiftUI & Safety Rules (Enforced by `scripts/verify_swift.py`)
- Production Swift code (`YolloaApp/`, `YolloaWidgets/`) must contain **zero**: `try!`, `as!`, force-unwraps (`!` on `URL(string:)`, `.first!`, `.last!`, or any optional), `UIScreen.main`, `TODO`/`FIXME`, `fatalError("Not implemented...")` placeholders, or hardcoded secrets.
- Every file using `glassEffect` or `Material` (e.g., `.ultraThinMaterial`, `.regularMaterial`, `.thinMaterial`, `.thickMaterial`) must check `accessibilityReduceTransparency`.
- `@Model` may only annotate `class` declarations; every SwiftUI `View` struct must declare `var body: some View`; no duplicate top-level type names within `YolloaApp` or `YolloaWidgets`.
- Every `YolloaApp/Features/<Name>` directory must have matching test coverage (`XCTAssert*` or `#expect`) under `YolloaAppTests/`.

### SwiftLint Strict Thresholds (`.swiftlint.yml`)
Linted paths: `YolloaApp` and `YolloaAppTests` (run with `swiftlint lint --strict`):
- `line_length`: warning `130`, error `160` (ignores comments and URLs)
- `file_length`: warning `500`, error `800`
- `type_body_length`: warning `300`, error `500`
- `function_body_length`: warning `80`, error `120`
- Opt-in rules: `sorted_imports` (`grouping: attributes`), `empty_count`, `explicit_init`, `first_where`, `force_unwrap` (error), `force_cast` (error), `force_try` (error)

## 5. Local Verification Commands

### Linux / macOS Static Checks
```bash
python3 -m unittest discover -s scripts/tests -v
python3 scripts/verify_swift.py --root . --strict
```

### macOS / Xcode Checks
```bash
swiftlint lint --strict
xcodegen generate --spec project.yml
xcodebuild test \
  -project Yolloa.xcodeproj \
  -scheme YolloaApp \
  -destination "platform=iOS Simulator,id=<SIM_UDID>" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO
```

## 6. Git, Branches & CI Workflow Rules

- **`main` & `factory/**`** (plus PRs targeting `main`) trigger **`iOS CI`** (`.github/workflows/ios-ci.yml`):
  - `static-verification` (`ubuntu-latest`): runs `scripts/tests` and `verify_swift.py --root . --strict`.
  - `ios-build-and-test` (`macos-15`): runs `swiftlint lint --strict`, `xcodegen generate --spec project.yml`, boots an iOS 18 iPhone Simulator, and runs `xcodebuild test`.
- **`ci/unsigned-ipa`** (and `workflow_dispatch`) triggers **`Build Unsigned IPA`** (`.github/workflows/build-unsigned-ipa.yml`): archives Release `YolloaApp` with code signing disabled and uploads `YolloaApp-unsigned.ipa` (artifact `YolloaApp-unsigned-ipa`).
- Use **Conventional Commits** (`feat:`, `fix:`, `chore:`, `docs:`, etc.) with **no AI attribution trailers**.
- **Never** include CI skip directives (e.g., `skip ci` tags) in commit messages, PR titles, PR bodies, or squash-merge messages.
