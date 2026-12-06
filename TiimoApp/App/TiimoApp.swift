import SwiftData
import SwiftUI

@main
struct TiimoApp: App {
    private let containerResult: Result<ModelContainer, Error>

    init() {
        do {
            let persistent = try TiimoModelContainerFactory.makeContainer(inMemory: false)
            containerResult = .success(persistent)
        } catch {
            do {
                let fallback = try TiimoModelContainerFactory.makeContainer(inMemory: true)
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
                TiimoRootContainerView()
                    .modelContainer(container)
            case .failure(let error):
                TiimoContainerRecoveryView(errorMessage: error.localizedDescription)
            }
        }
    }
}

private struct TiimoContainerRecoveryView: View {
    let errorMessage: String

    var body: some View {
        ScrollView {
            VStack(spacing: TiimoSpacing.lg) {
                TiimoOrbMascotView(mood: .thinking, size: 72)

                Text("Unable to open local storage")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text(
                    "Tiimo couldn't initialize its on-device SwiftData workspace. "
                        + "Please restart the app or verify available storage."
                )
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
                .multilineTextAlignment(.center)

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.tertiaryInk)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(TiimoSpacing.xl)
            .frame(maxWidth: .infinity)
            .tiimoCardStyle()
            .padding(TiimoSpacing.lg)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .accessibilityElement(children: .combine)
    }
}
