import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Compact OLED banner showing on-device setup controls, readiness, and device RAM guidance.
@MainActor
public struct GemmaModelStatusBannerView: View {
    public let downloadState: ModelDownloadState
    public let ramWarningMessage: String?
    public let onDownload: () -> Void
    public let onPause: () -> Void
    public let onResume: () -> Void
    public let onRetry: () -> Void

    public init(
        downloadState: ModelDownloadState,
        ramWarningMessage: String?,
        onDownload: @escaping () -> Void,
        onPause: @escaping () -> Void,
        onResume: @escaping () -> Void,
        onRetry: @escaping () -> Void
    ) {
        self.downloadState = downloadState
        self.ramWarningMessage = ramWarningMessage
        self.onDownload = onDownload
        self.onPause = onPause
        self.onResume = onResume
        self.onRetry = onRetry
    }

    public var body: some View {
        VStack(spacing: YolloaSpacing.xs) {
            if let warning = ramWarningMessage {
                ramWarningPill(warning)
            }
            downloadStateCard
        }
        .padding(.horizontal, YolloaSpacing.md)
        .padding(.bottom, YolloaSpacing.xs)
    }
}

private extension GemmaModelStatusBannerView {
    var amberTint: Color {
        YolloaColor.hex("#FFB36B")
    }

    var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
    }

    func ramWarningPill(_ message: String) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(amberTint)
                .accessibilityHidden(true)

            Text(message)
                .font(YolloaTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .padding(.vertical, YolloaSpacing.xs)
        .background(amberTint.opacity(0.16), in: cardShape)
        .overlay(cardShape.strokeBorder(amberTint.opacity(0.35), lineWidth: 1))
    }

    struct ActionRowContent {
        let icon: String
        let tint: Color
        let title: String
        let buttonTitle: String
        let accessibilityHint: String
        let useCosmicLatteFill: Bool
    }

    @ViewBuilder
    var downloadStateCard: some View {
        switch downloadState {
        case .notDownloaded:
            actionRow(
                ActionRowContent(
                    icon: "arrow.down.circle.fill",
                    tint: YolloaColor.cosmicLatte,
                    title: "Get Yolloa ready (2.6 GB)",
                    buttonTitle: "Download",
                    accessibilityHint: "Prepares Yolloa for private on-device planning",
                    useCosmicLatteFill: true
                ),
                action: onDownload
            )
        case .downloading(let progress, let bytesWritten, let totalBytes):
            downloadingCard(progress: progress, bytesWritten: bytesWritten, totalBytes: totalBytes)
        case .paused(let progress):
            let pct = Int((progress * 100).rounded())
            actionRow(
                ActionRowContent(
                    icon: "pause.circle.fill",
                    tint: amberTint,
                    title: "Yolloa setup paused • \(pct)%",
                    buttonTitle: "Resume",
                    accessibilityHint: "Resumes getting Yolloa ready",
                    useCosmicLatteFill: false
                ),
                action: onResume
            )
        case .failed(let message):
            actionRow(
                ActionRowContent(
                    icon: "exclamationmark.circle.fill",
                    tint: YolloaColor.destructive,
                    title: message,
                    buttonTitle: "Retry",
                    accessibilityHint: "Retries getting Yolloa ready",
                    useCosmicLatteFill: false
                ),
                action: onRetry
            )
        case .ready:
            readyBadge
        }
    }

    func actionRow(_ content: ActionRowContent, action: @escaping () -> Void) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: content.icon)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(content.tint)
                .accessibilityHidden(true)

            Text(content.title)
                .font(YolloaTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: YolloaSpacing.xs)

            capsuleButton(
                title: content.buttonTitle,
                tint: content.tint,
                useCosmicLatteFill: content.useCosmicLatteFill,
                hint: content.accessibilityHint,
                action: action
            )
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .padding(.vertical, 6)
        .background(YolloaColor.aiSurfaceElevated, in: cardShape)
        .overlay(cardShape.strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1))
    }

    func downloadingCard(progress: Double, bytesWritten: Int64, totalBytes: Int64) -> some View {
        let clamped = min(1.0, max(0.0, progress))
        let pct = Int((clamped * 100).rounded())
        let byteText = ModelDownloadManager.formattedByteProgress(
            bytesWritten: bytesWritten,
            totalBytes: totalBytes
        )

        return HStack(spacing: YolloaSpacing.xs) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: YolloaSpacing.xs) {
                    Text("Getting Yolloa ready • \(pct)%")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(Color.white)
                    Spacer(minLength: 0)
                    Text(byteText)
                        .font(YolloaTypography.caption.monospacedDigit())
                        .foregroundStyle(YolloaColor.aiSecondaryInk)
                }

                ProgressView(value: clamped)
                    .tint(YolloaColor.cosmicLatte)
            }

            capsuleButton(
                title: "Pause",
                tint: YolloaColor.cosmicLatte,
                useCosmicLatteFill: true,
                hint: "Pauses getting Yolloa ready",
                action: onPause
            )
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .padding(.vertical, YolloaSpacing.xs)
        .background(YolloaColor.aiSurfaceElevated, in: cardShape)
        .overlay(cardShape.strokeBorder(YolloaColor.aiSurfaceBorder, lineWidth: 1))
    }

    var readyBadge: some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: "cpu")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(YolloaColor.success)
                .accessibilityHidden(true)

            Text("Yolloa is awake and ready")
                .font(YolloaTypography.caption)
                .foregroundStyle(Color.white.opacity(0.9))

            Spacer(minLength: 0)

            Image(systemName: "sparkles")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(YolloaColor.cosmicLatte)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, YolloaSpacing.sm)
        .padding(.vertical, YolloaSpacing.xs)
        .background(YolloaColor.aiSurfaceElevated, in: cardShape)
        .overlay(cardShape.strokeBorder(YolloaColor.success.opacity(0.32), lineWidth: 1))
    }

    func capsuleButton(
        title: String,
        tint: Color,
        useCosmicLatteFill: Bool,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(YolloaTypography.caption)
                .foregroundStyle(useCosmicLatteFill ? YolloaColor.cosmicLatteInk : Color.white)
                .padding(.horizontal, YolloaSpacing.sm)
                .frame(minHeight: 44)
                .background(
                    useCosmicLatteFill ? YolloaColor.cosmicLatte : tint.opacity(0.28),
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(
                        useCosmicLatteFill ? YolloaColor.cosmicLatteBorder : tint.opacity(0.55),
                        lineWidth: 1
                    )
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}

#if canImport(UIKit)
/// UIKit camera capture sheet delivering JPEG data back to SwiftUI.
struct GemmaCameraPickerSheet: UIViewControllerRepresentable {
    let onCapture: (Data) -> Void
    let onCancel: () -> Void

    static var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onCapture: onCapture, onCancel: onCancel)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onCapture: (Data) -> Void
        let onCancel: () -> Void

        init(onCapture: @escaping (Data) -> Void, onCancel: @escaping () -> Void) {
            self.onCapture = onCapture
            self.onCancel = onCancel
        }

        nonisolated func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            let jpegData = (info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9)
            MainActor.assumeIsolated {
                if let jpegData {
                    onCapture(jpegData)
                } else {
                    onCancel()
                }
            }
        }

        nonisolated func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            MainActor.assumeIsolated {
                onCancel()
            }
        }
    }
}
#endif
