import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

#if canImport(UIKit)
@MainActor
final class LiviiAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        LiviiModelDownloadManager.handleBackgroundSessionEvents(
            identifier: identifier,
            completionHandler: completionHandler
        )
    }
}
#endif

@main
struct LiviiApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(LiviiAppDelegate.self) private var appDelegate
    #endif
    private let containerResult: Result<(container: ModelContainer, tier: LiviiModelStorageTier), Error>

    init() {
        do {
            let resolved = try LiviiModelContainerFactory.makeContainerWithTier(inMemory: false)
            containerResult = .success(resolved)
        } catch {
            do {
                let fallback = try LiviiModelContainerFactory.makeContainerWithTier(inMemory: true)
                containerResult = .success(fallback)
            } catch let fallbackError {
                containerResult = .failure(fallbackError)
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            switch containerResult {
            case .success(let resolved):
                LiviiRootContainerView(
                    isUsingInMemoryFallback: resolved.tier == .inMemory
                )
                .modelContainer(resolved.container)
            case .failure(let error):
                LiviiContainerRecoveryView(errorMessage: error.localizedDescription)
            }
        }
    }
}

private struct LiviiContainerRecoveryView: View {
    let errorMessage: String

    var body: some View {
        ScrollView {
            VStack(spacing: LiviiSpacing.lg) {
                LiviiOrbMascotView(mood: .thinking, size: 72)

                Text("Unable to open local storage")
                    .font(LiviiTypography.editorialHeadline)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text(
                    "Livii couldn't initialize its on-device SwiftData workspace. "
                        + "Please restart the app or verify available storage."
                )
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.secondaryInk)
                .multilineTextAlignment(.center)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.tertiaryInk)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(LiviiSpacing.xl)
            .frame(maxWidth: .infinity)
            .liviiCardStyle()
            .padding(LiviiSpacing.lg)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }
}
