import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Compact cosmic banner showing Gemma 4 E2B download controls, readiness, and device RAM guidance.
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
        VStack(spacing: TiimoSpacing.xs) {
            if let warning = ramWarningMessage {
                ramWarningPill(warning)
            }
            downloadStateCard
        }
        .padding(.horizontal, TiimoSpacing.md)
        .padding(.bottom, TiimoSpacing.xs)
    }
}

private extension GemmaModelStatusBannerView {
    var amberTint: Color {
        TiimoColor.hex("#FFB36B")
    }

    var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
    }

    func ramWarningPill(_ message: String) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(amberTint)
                .accessibilityHidden(true)

            Text(message)
                .font(TiimoTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, TiimoSpacing.sm)
        .padding(.vertical, TiimoSpacing.xs)
        .background(amberTint.opacity(0.16), in: cardShape)
        .overlay(cardShape.strokeBorder(amberTint.opacity(0.35), lineWidth: 1))
    }

    @ViewBuilder
    var downloadStateCard: some View {
        switch downloadState {
        case .notDownloaded:
            actionRow(
                icon: "arrow.down.circle.fill",
                tint: TiimoColor.periwinkleAccent,
                title: "Gemma 4 E2B (2.6 GB)",
                buttonTitle: "Download",
                accessibilityHint: "Downloads the on-device Gemma 4 E2B model",
                action: onDownload
            )
        case .downloading(let progress, let bytesWritten, let totalBytes):
            downloadingCard(progress: progress, bytesWritten: bytesWritten, totalBytes: totalBytes)
        case .paused(let progress):
            let pct = Int((progress * 100).rounded())
            actionRow(
                icon: "pause.circle.fill",
                tint: amberTint,
                title: "Download paused • \(pct)%",
                buttonTitle: "Resume",
                accessibilityHint: "Resumes downloading the on-device Gemma 4 E2B model",
                action: onResume
            )
        case .failed(let message):
            actionRow(
                icon: "exclamationmark.circle.fill",
                tint: TiimoColor.destructive,
                title: message,
                buttonTitle: "Retry",
                accessibilityHint: "Retries downloading the on-device Gemma 4 E2B model",
                action: onRetry
            )
        case .ready:
            readyBadge
        }
    }

    func actionRow(
        icon: String,
        tint: Color,
        title: String,
        buttonTitle: String,
        accessibilityHint: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: icon)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            Text(title)
                .font(TiimoTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: TiimoSpacing.xs)

            capsuleButton(title: buttonTitle, tint: tint, hint: accessibilityHint, action: action)
        }
        .padding(.horizontal, TiimoSpacing.sm)
        .padding(.vertical, 6)
        .background(TiimoColor.aiBubble.opacity(0.92), in: cardShape)
        .overlay(cardShape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }

    func downloadingCard(progress: Double, bytesWritten: Int64, totalBytes: Int64) -> some View {
        let clamped = min(1.0, max(0.0, progress))
        let pct = Int((clamped * 100).rounded())
        let byteText = ModelDownloadManager.formattedByteProgress(
            bytesWritten: bytesWritten,
            totalBytes: totalBytes
        )

        return HStack(spacing: TiimoSpacing.xs) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: TiimoSpacing.xs) {
                    Text("Downloading Gemma 4 E2B • \(pct)%")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(Color.white)
                    Spacer(minLength: 0)
                    Text(byteText)
                        .font(TiimoTypography.caption.monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                ProgressView(value: clamped)
                    .tint(TiimoColor.periwinkleAccent)
            }

            capsuleButton(
                title: "Pause",
                tint: TiimoColor.periwinkleAccent,
                hint: "Pauses the model download",
                action: onPause
            )
        }
        .padding(.horizontal, TiimoSpacing.sm)
        .padding(.vertical, TiimoSpacing.xs)
        .background(TiimoColor.aiBubble.opacity(0.92), in: cardShape)
        .overlay(cardShape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }

    var readyBadge: some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: "cpu")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(TiimoColor.success)
                .accessibilityHidden(true)

            Text("Gemma 4 E2B ready on device")
                .font(TiimoTypography.caption)
                .foregroundStyle(Color.white.opacity(0.9))

            Spacer(minLength: 0)

            Image(systemName: "sparkles")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(TiimoColor.hex("#D5C8F8"))
                .accessibilityHidden(true)
        }
        .padding(.horizontal, TiimoSpacing.sm)
        .padding(.vertical, TiimoSpacing.xs)
        .background(TiimoColor.aiBubble.opacity(0.78), in: cardShape)
        .overlay(cardShape.strokeBorder(TiimoColor.success.opacity(0.32), lineWidth: 1))
    }

    func capsuleButton(
        title: String,
        tint: Color,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(TiimoTypography.caption)
                .foregroundStyle(Color.white)
                .padding(.horizontal, TiimoSpacing.sm)
                .frame(minHeight: 44)
                .background(tint.opacity(0.28), in: Capsule())
                .overlay(Capsule().strokeBorder(tint.opacity(0.55), lineWidth: 1))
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
