import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

#if canImport(UIKit)
@MainActor
final class NebliiAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        NebliiModelDownloadManager.handleBackgroundSessionEvents(
            identifier: identifier,
            completionHandler: completionHandler
        )
    }
}
#endif

@main
struct NebliiApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(NebliiAppDelegate.self) private var appDelegate
    #endif
    private let containerResult: Result<(container: ModelContainer, tier: NebliiModelStorageTier), Error>

    init() {
        do {
            let resolved = try NebliiModelContainerFactory.makeContainerWithTier(inMemory: false)
            containerResult = .success(resolved)
        } catch {
            do {
                let fallback = try NebliiModelContainerFactory.makeContainerWithTier(inMemory: true)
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
                NebliiRootContainerView(
                    isUsingInMemoryFallback: resolved.tier == .inMemory
                )
                .modelContainer(resolved.container)
            case .failure(let error):
                NebliiContainerRecoveryView(errorMessage: error.localizedDescription)
            }
        }
    }
}

private struct NebliiContainerRecoveryView: View {
    let errorMessage: String

    var body: some View {
        ScrollView {
            VStack(spacing: NebliiSpacing.lg) {
                NebliiOrbMascotView(mood: .thinking, size: 72)

                Text("Unable to open local storage")
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text(
                    "Neblii couldn't initialize its on-device SwiftData workspace. "
                        + "Please restart the app or verify available storage."
                )
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .multilineTextAlignment(.center)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.tertiaryInk)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(NebliiSpacing.xl)
            .frame(maxWidth: .infinity)
            .nebliiCardStyle()
            .padding(NebliiSpacing.lg)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }
}
