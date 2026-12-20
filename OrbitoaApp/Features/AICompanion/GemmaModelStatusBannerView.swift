import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Compact cosmic banner showing Orbitoa on-device setup controls, readiness, and device RAM guidance.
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

    private var shouldShowBanner: Bool {
        if ramWarningMessage != nil { return true }
        if case .ready = downloadState { return false }
        return true
    }

    public var body: some View {
        if shouldShowBanner {
            VStack(spacing: OrbitoaSpacing.xs) {
                if let warning = ramWarningMessage {
                    ramWarningPill(warning)
                }
                downloadStateCard
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.bottom, OrbitoaSpacing.xs)
        }
    }
}

private extension GemmaModelStatusBannerView {
    var amberTint: Color {
        OrbitoaColor.hex("#FFB36B")
    }

    var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
    }

    func ramWarningPill(_ message: String) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(amberTint)
                .accessibilityHidden(true)

            Text(message)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, OrbitoaSpacing.xs)
        .background(amberTint.opacity(0.16), in: cardShape)
        .overlay(cardShape.strokeBorder(amberTint.opacity(0.35), lineWidth: 1))
    }

    struct ActionRowContent {
        let icon: String
        let tint: Color
        let title: String
        let buttonTitle: String
        let accessibilityHint: String
    }

    @ViewBuilder
    var downloadStateCard: some View {
        switch downloadState {
        case .notDownloaded:
            actionRow(
                ActionRowContent(
                    icon: "arrow.down.circle.fill",
                    tint: OrbitoaColor.cosmicLatte,
                    title: "Get Orbitoa ready (2.6 GB)",
                    buttonTitle: "Download",
                    accessibilityHint: "Prepares Orbitoa for private on-device planning"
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
                    title: "Orbitoa setup paused • \(pct)%",
                    buttonTitle: "Resume",
                    accessibilityHint: "Resumes getting Orbitoa ready"
                ),
                action: onResume
            )
        case .failed(let message):
            actionRow(
                ActionRowContent(
                    icon: "exclamationmark.circle.fill",
                    tint: OrbitoaColor.destructive,
                    title: message,
                    buttonTitle: "Retry",
                    accessibilityHint: "Retries getting Orbitoa ready"
                ),
                action: onRetry
            )
        case .ready:
            readyBadge
        }
    }

    func actionRow(_ content: ActionRowContent, action: @escaping () -> Void) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: content.icon)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(content.tint)
                .accessibilityHidden(true)

            Text(content.title)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(Color.white)
                .lineLimit(2)

            Spacer(minLength: OrbitoaSpacing.xs)

            capsuleButton(
                title: content.buttonTitle,
                tint: content.tint,
                hint: content.accessibilityHint,
                action: action
            )
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, 6)
        .background(OrbitoaColor.aiBubble.opacity(0.92), in: cardShape)
        .overlay(cardShape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }

    func downloadingCard(progress: Double, bytesWritten: Int64, totalBytes: Int64) -> some View {
        let clamped = min(1.0, max(0.0, progress))
        let pct = Int((clamped * 100).rounded())
        let byteText = ModelDownloadManager.formattedByteProgress(
            bytesWritten: bytesWritten,
            totalBytes: totalBytes
        )

        return HStack(spacing: OrbitoaSpacing.xs) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Text("Getting Orbitoa ready • \(pct)%")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(Color.white)
                    Spacer(minLength: 0)
                    Text(byteText)
                        .font(OrbitoaTypography.caption.monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.75))
                }

                ProgressView(value: clamped)
                    .tint(OrbitoaColor.cosmicLatte)
            }

            capsuleButton(
                title: "Pause",
                tint: OrbitoaColor.cosmicLatte,
                hint: "Pauses getting Orbitoa ready",
                action: onPause
            )
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, OrbitoaSpacing.xs)
        .background(OrbitoaColor.aiBubble.opacity(0.92), in: cardShape)
        .overlay(cardShape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
    }

    var readyBadge: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "cpu")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(OrbitoaColor.success)
                .accessibilityHidden(true)

            Text("Orbitoa is awake and ready")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(Color.white.opacity(0.9))

            Spacer(minLength: 0)

            Image(systemName: "sparkles")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(OrbitoaColor.cosmicLatte)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, OrbitoaSpacing.sm)
        .padding(.vertical, OrbitoaSpacing.xs)
        .background(OrbitoaColor.aiBubble.opacity(0.78), in: cardShape)
        .overlay(cardShape.strokeBorder(OrbitoaColor.success.opacity(0.32), lineWidth: 1))
    }

    func capsuleButton(
        title: String,
        tint: Color,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(OrbitoaTypography.caption.weight(.semibold))
                .foregroundStyle(OrbitoaColor.cosmicLatteInk)
                .padding(.horizontal, OrbitoaSpacing.sm)
                .frame(minHeight: 36)
                .background(tint, in: Capsule())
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
