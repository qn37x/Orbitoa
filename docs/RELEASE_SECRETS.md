# Release & TestFlight Signing Secrets (`Livii`)

This repository ships two independent manual release workflows:

- **`.github/workflows/build-unsigned-ipa.yml`** — builds `LiviiApp-unsigned.ipa` using the `Release` configuration (`LiviiApp/App/LiviiApp.entitlements`) for free sideloading. Untouched by App Store signing.
- **`.github/workflows/release-testflight.yml`** — builds, signs, exports, and uploads `LiviiApp.ipa` to **App Store Connect / TestFlight** using the `AppStore` configuration (`LiviiApp/App/LiviiApp.AppStore.entitlements`).

## App Store Build Configuration & Capabilities

In `project.yml`, the `AppStore` configuration (used exclusively by `release-testflight.yml`) switches `LiviiApp` to `LiviiApp/App/LiviiApp.AppStore.entitlements` and sets `ENABLE_IN_APP_PURCHASE: YES`:

- **`com.apple.developer.kernel.increased-memory-limit` (`true`)** — raises iOS Jetsam memory ceiling for on-device Qwen 3.5 MLX inference.
- **`com.apple.security.application-groups` (`group.com.livii.shared`)** — shared container for `LiviiWidgets` and Live Activities.
- **`com.apple.developer.applesignin` (`Default`)** — Sign in with Apple capability.
- **In-App Purchase (StoreKit 2)** — enabled on the `com.livii.app` App ID in Apple Developer Portal (no extra entitlements plist key required).

`Debug` and `Release` continue to use `LiviiApp/App/LiviiApp.entitlements` so free sideloading never fails on stripped entitlements.

## Required GitHub Repository Secrets

Configure these under **Settings → Secrets and variables → Actions → Repository secrets**:

| Secret Name | Required | Description |
| --- | --- | --- |
| `BUILD_CERTIFICATE_BASE64` | Yes | Base64-encoded Apple Distribution certificate (`.p12`). |
| `P12_PASSWORD` | Yes | Password protecting the `.p12` distribution certificate. |
| `BUILD_PROVISION_PROFILE_BASE64` | Yes | Base64-encoded App Store Distribution `.mobileprovision` for `com.livii.app` (with In-App Purchase & Increased Memory Limit enabled). |
| `KEYCHAIN_PASSWORD` | Yes | Any strong random string used to create and unlock the ephemeral CI signing keychain. |
| `APP_STORE_CONNECT_API_KEY_ID` | Yes* | 10-character Key ID of your App Store Connect API Key (App Manager or Admin role). |
| `APP_STORE_CONNECT_ISSUER_ID` | Yes* | UUID Issuer ID shown at the top of **App Store Connect → Users and Access → Integrations → Keys**. |
| `APP_STORE_CONNECT_API_KEY_BASE64` | Yes* | Base64-encoded contents of `AuthKey_<KEY_ID>.p8`. |
| `WIDGETS_PROVISION_PROFILE_BASE64` | Recommended | Base64-encoded App Store Distribution `.mobileprovision` for embedded extension `com.livii.app.widgets`. |

\*Required when `upload_to_testflight` is `true` (default).

## Encoding Files to Base64

### Linux
```bash
base64 -w 0 distribution.p12
base64 -w 0 Livii_AppStore.mobileprovision
base64 -w 0 AuthKey_XXXXXXXXXX.p8
```

### macOS
```bash
base64 -i distribution.p12 | pbcopy
base64 -i Livii_AppStore.mobileprovision | pbcopy
base64 -i AuthKey_XXXXXXXXXX.p8 | pbcopy
```

## Triggering a TestFlight Release

1. Open **GitHub → Actions → Release TestFlight**.
2. Click **Run workflow** on `main`.
3. Optionally specify `build_number` (defaults to the GitHub Actions run number) and keep `upload_to_testflight = true`.
4. The workflow imports the certificate and profiles into an ephemeral keychain, archives with `-configuration AppStore`, exports `LiviiApp.ipa`, uploads it to TestFlight via `xcrun altool --upload-app`, and deletes all temporary signing files and the ephemeral keychain in an `if: always()` cleanup step.
