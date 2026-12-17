import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

#if canImport(UIKit)
@MainActor
final class OrbitoaAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        ModelDownloadManager.handleBackgroundSessionEvents(
            identifier: identifier,
            completionHandler: completionHandler
        )
    }
}
#endif

@main
struct OrbitoaApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(OrbitoaAppDelegate.self) private var appDelegate
    #endif
    private let containerResult: Result<ModelContainer, Error>

    init() {
        do {
            let persistent = try OrbitoaModelContainerFactory.makeContainer(inMemory: false)
            containerResult = .success(persistent)
        } catch {
            do {
                let fallback = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
                containerResult = .success(fallback)
            } catch let fallbackError {
                containerResult = .failure(fallbackError)
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            switch containerResult {
            case .success(let container):
                OrbitoaRootContainerView()
                    .modelContainer(container)
            case .failure(let error):
                OrbitoaContainerRecoveryView(errorMessage: error.localizedDescription)
            }
        }
    }
}

private struct OrbitoaContainerRecoveryView: View {
    let errorMessage: String

    var body: some View {
        ScrollView {
            VStack(spacing: OrbitoaSpacing.lg) {
                OrbitoaOrbMascotView(mood: .thinking, size: 72)

                Text("Unable to open local storage")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text(
                    "Orbitoa couldn't initialize its on-device SwiftData workspace. "
                        + "Please restart the app or verify available storage."
                )
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .multilineTextAlignment(.center)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.tertiaryInk)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(OrbitoaSpacing.xl)
            .frame(maxWidth: .infinity)
            .orbitoaCardStyle()
            .padding(OrbitoaSpacing.lg)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }
}
