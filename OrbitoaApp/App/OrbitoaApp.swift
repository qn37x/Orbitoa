import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

#if canImport(UIKit)
@MainActor
final class YolloaAppDelegate: NSObject, UIApplicationDelegate {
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
struct YolloaApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(YolloaAppDelegate.self) private var appDelegate
    #endif
    private let containerResult: Result<ModelContainer, Error>

    init() {
        do {
            let persistent = try YolloaModelContainerFactory.makeContainer(inMemory: false)
            containerResult = .success(persistent)
        } catch {
            do {
                let fallback = try YolloaModelContainerFactory.makeContainer(inMemory: true)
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
                YolloaRootContainerView()
                    .modelContainer(container)
            case .failure(let error):
                YolloaContainerRecoveryView(errorMessage: error.localizedDescription)
            }
        }
    }
}

private struct YolloaContainerRecoveryView: View {
    let errorMessage: String

    var body: some View {
        ScrollView {
            VStack(spacing: YolloaSpacing.lg) {
                YolloaOrbMascotView(mood: .thinking, size: 72)

                Text("Unable to open local storage")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text(
                    "Yolloa couldn't initialize its on-device SwiftData workspace. "
                        + "Please restart the app or verify available storage."
                )
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .multilineTextAlignment(.center)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.tertiaryInk)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(YolloaSpacing.xl)
            .frame(maxWidth: .infinity)
            .yolloaCardStyle()
            .padding(YolloaSpacing.lg)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }
}
