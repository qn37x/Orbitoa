# Livii Contributor & Agent Guide

Guidance for contributors and coding agents working in the **Livii** iOS repository.

## 1. Project Overview & Targets

Livii is a native iOS 26.0 visual daily planner built with Swift 6 strict concurrency (`SWIFT_VERSION: "6.0"`, `SWIFT_STRICT_CONCURRENCY: complete`, Xcode 26) using SwiftUI, SwiftData, WidgetKit, ActivityKit, AppIntents, and on-device Qwen 3.5 multimodal inference via `mlx-swift-lm` (`https://github.com/ml-explore/mlx-swift-lm`, `from: 2.31.3`, `MLXVLM` & `MLXLMCommon`).

- **`Livii`** (`project.yml` / `Package.swift`): XcodeGen project specification and SwiftPM package manifest.
- **`LiviiApp`** (`com.livii.app`): Main iOS application target (iOS 26.0+, iPhone & iPad) embedding `LiviiWidgets`, `MLXVLM`, and `MLXLMCommon`.
- **`LiviiWidgets`** (`com.livii.app.widgets`): WidgetKit & ActivityKit app extension (`APPLICATION_EXTENSION_API_ONLY: YES`), sharing `LiviiApp/SystemIntegrations/LiviiFocusActivityAttributes.swift`.
- **`LiviiAppTests`** (`com.livii.app.tests`): Unit and integration `XCTest` bundle hosted by `LiviiApp`.
- **`LiviiDesignSystem`**: SwiftPM library product in `Package.swift` backed by `LiviiApp/DesignSystem`.
- **`LiviiApp-unsigned.ipa`**: Unsigned Release IPA packaged from `LiviiApp.xcarchive` for sideloading.

## 2. Naming & Branding Rules

Exclusively use canonical Livii identifiers across code, docs, tests, plists, entitlements, and commit messages:

- Targets & packages: `Livii`, `LiviiApp`, `LiviiWidgets`, `LiviiAppTests`, `LiviiDesignSystem`
- App Group identifier: `group.com.livii.shared`
- Deep-link URL scheme: `livii://`
- Unsigned build artifact: `LiviiApp-unsigned.ipa`

Never introduce any legacy or alternate app names.

## 3. Repository Layout

- `LiviiApp/`
  - `App/` — `@main` entry point (`LiviiApp.swift`), `Info.plist`, `LiviiApp.entitlements`
  - `DesignSystem/` — Theme colors, typography, tokens, reusable UI components (`LiviiDesignSystem`)
  - `Features/` — Feature modules: `AICompanion`, `Auth`, `Calendars`, `FocusTimer`, `Onboarding`, `Progress`, `Routines`, `Settings`, `TaskComposer`, `Today`, `TodoInbox`
  - `Models/` — 9 SwiftData `@Model` entities and shared enums
  - `Navigation/` — `AppTab`, `AppRoute`, `AppRouter`, `LiviiTabShellView`
  - `Persistence/` — `LiviiPersistence.swift` (`LiviiAppGroup`, `WidgetTaskSnapshot`, `FocusActivitySnapshot`, `LiviiSharedDefaults`, `LiviiSeedStore`) and `LiviiModelContainerFactory.swift` (`LiviiModelStorageTier`, `LiviiModelContainerFactory`)
  - `RootWiring/` — `LiviiRootCoordinator`, `LiviiRootContainerView`, `LiviiRouteDestinationView`, `LiviiSheetDestinationView`
  - `Services/OnDeviceAI/` — On-device Qwen 3.5 (2B / 4B) integration using `mlx-swift-lm` (`LiviiCompanionService`, `LiviiImagePreprocessor`, `LiviiInferenceRuntime`, `LiviiModelDownloadManager`, `LiviiModelTierSelector`, `LiviiPlannerEngine`, `LiviiTaskStoreBridge`, `LiviiTaskTools`)
  - `SystemIntegrations/` — `LiviiAppIntents`, `LiviiFocusActivityAttributes`, `LiviiLiveActivityManager`, `WidgetGalleryGuideView`, `WidgetGalleryPreviewCards`
- `LiviiWidgets/` — Home/Lock Screen widgets, Focus Live Activity, `LiviiWidgetStore`, `Info.plist`, `LiviiWidgets.entitlements`
- `LiviiAppTests/` — XCTest suites organized by feature and integration boundary
- `scripts/` — Static Swift verifier (`verify_swift.py`) and Python unit tests (`scripts/tests/`)
- `.github/workflows/` — `ios-ci.yml` and `build-unsigned-ipa.yml`

## 4. Critical Swift 6, SwiftData & Sideloading Invariants

### Swift 6.1.2 SILGen Safety
- Never instantiate `@MainActor` types or `actor`s directly as default parameter values in `init` or `func` signatures (causes Swift 6.1.2 SILGen crashes).
- Always declare `param: ServiceType? = nil` and resolve `param ?? ServiceType()` inside the initializer/function body. Enforced automatically by `scripts/verify_swift.py`.

### Entitlement-Safe Persistence & Sideloading
- Unsigned IPAs sideloaded with free Apple IDs have their bundle ID rewritten and custom App Group / CloudKit entitlements stripped. Never assume `group.com.livii.shared` or CloudKit is available at runtime.
- Always probe `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` before attempting an App Group store URL.
- Explicitly pass `cloudKitDatabase: .none` (and `groupContainer: .none` for in-memory configurations) to `ModelConfiguration`.
- Maintain the 3-tier `LiviiModelContainerFactory` fallback chain:
  1. App Group container URL (when accessible)
  2. Local `Application Support/Livii/Livii.store`
  3. In-memory fallback (`isStoredInMemoryOnly: true`)
- In `LiviiSharedDefaults` and `LiviiWidgetStore`, check `FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:)` before opening the shared App Group `UserDefaults` suite (`group.com.livii.shared`), falling back cleanly to `UserDefaults.standard`.

### Accessibility, SwiftUI & Safety Rules (Enforced by `scripts/verify_swift.py`)
- Production Swift code (`LiviiApp/`, `LiviiWidgets/`) must contain **zero**: `try!`, `as!`, force-unwraps (`!` on `URL(string:)`, `.first!`, `.last!`, or any optional), `UIScreen.main`, `TODO`/`FIXME`, `fatalError("Not implemented...")` placeholders, or hardcoded secrets.
- Every file using `glassEffect` or `Material` (e.g., `.ultraThinMaterial`, `.regularMaterial`, `.thinMaterial`, `.thickMaterial`) must check `accessibilityReduceTransparency`.
- `@Model` may only annotate `class` declarations; every SwiftUI `View` struct must declare `var body: some View`; no duplicate top-level type names within `LiviiApp` or `LiviiWidgets`.
- Every `LiviiApp/Features/<Name>` directory must have matching test coverage (`XCTAssert*` or `#expect`) under `LiviiAppTests/`.

### SwiftLint Strict Thresholds (`.swiftlint.yml`)
Linted paths: `LiviiApp` and `LiviiAppTests` (run with `swiftlint lint --strict`):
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
  -project Livii.xcodeproj \
  -scheme LiviiApp \
  -destination "platform=iOS Simulator,id=<SIM_UDID>" \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_REQUIRED=NO
```

## 6. Git, Branches & CI Workflow Rules

- **`main` & `factory/**`** (plus PRs targeting `main`) trigger **`iOS CI`** (`.github/workflows/ios-ci.yml`):
  - `static-verification` (`ubuntu-latest`): runs `scripts/tests` and `verify_swift.py --root . --strict`.
  - `ios-build-and-test` (`macos-26`): runs `swiftlint lint --strict`, `xcodegen generate --spec project.yml`, boots an iOS 26 iPhone Simulator, and runs `xcodebuild test`.
- **`ci/unsigned-ipa`** (and `workflow_dispatch`) triggers **`Build Unsigned IPA`** (`.github/workflows/build-unsigned-ipa.yml`): archives Release `LiviiApp` with code signing disabled and uploads `LiviiApp-unsigned.ipa` (artifact `LiviiApp-unsigned-ipa`).
- Use **Conventional Commits** (`feat:`, `fix:`, `chore:`, `docs:`, etc.) with **no AI attribution trailers**.
- **Never** include CI skip directives (e.g., `skip ci` tags) in commit messages, PR titles, PR bodies, or squash-merge messages.

## 7. Graphify Knowledge Graph (Token-Saving Code Analysis)

Use **Graphify** (`graphifyy`) locally for zero-API-cost AST code indexing and architecture navigation before opening large Swift files. Build artifacts, caches, fonts, images, and `.xcodeproj`/`.xcarchive` bundles are excluded via `.graphifyignore` and `.gitignore`.

### Local Zero-API-Cost Workflow
```bash
pip install graphifyy
graphify extract . --code-only
graphify cluster-only . --no-label
graphify benchmark
```

### On-Demand Queries & Incremental Updates
```bash
graphify query "<question or symbol>"
graphify explain "<symbol>"
graphify path "<source_symbol>" "<target_symbol>"
graphify update .
```

### Best Practices for Agents
- Prefer on-demand CLI queries (`graphify query`, `graphify explain`, `graphify path`) over unbounded `PreToolUse` hooks so context injection stays tightly scoped and avoids unnecessary token overhead.
- Never commit `graphify-out/cache/`, `graphify-out/.graphify_*.json`, or `graphify-out/manifest.json`.