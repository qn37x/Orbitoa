import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Refactored modal sheet for first-time private on-device AI setup with Cosmic Latte visual feedback.
@MainActor
public struct ModelSetupModalView: View {
    public let downloadState: ModelDownloadState
    public let ramWarningMessage: String?
    public let modeLabel: String
    public let approximateSizeLabel: String
    public let onDownload: () -> Void
    public let onPause: () -> Void
    public let onResume: () -> Void
    public let onRetry: () -> Void
    public let onDismiss: () -> Void

    public init(
        downloadState: ModelDownloadState,
        ramWarningMessage: String?,
        modeLabel: String = LiviiModelTier.compact2B.userFacingModeLabel,
        approximateSizeLabel: String = LiviiModelTier.compact2B.approximateSizeLabel,
        onDownload: @escaping () -> Void,
        onPause: @escaping () -> Void,
        onResume: @escaping () -> Void,
        onRetry: @escaping () -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.downloadState = downloadState
        self.ramWarningMessage = ramWarningMessage
        self.modeLabel = modeLabel
        self.approximateSizeLabel = approximateSizeLabel
        self.onDownload = onDownload
        self.onPause = onPause
        self.onResume = onResume
        self.onRetry = onRetry
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(spacing: LiviiSpacing.lg) {
            Capsule()
                .fill(LiviiColor.hairlineBorder)
                .frame(width: 40, height: 4)
                .padding(.top, LiviiSpacing.sm)

            LiviiAIOrbStateView(state: orbState, size: 108)

            VStack(spacing: LiviiSpacing.xs) {
                Text(headline)
                    .font(LiviiTypography.outfit(size: 26, weight: .semibold, relativeTo: .title2))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text(subtitle)
                    .font(.system(.subheadline))
                    .foregroundStyle(LiviiColor.primaryInk.opacity(0.74))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, LiviiSpacing.md)

            if let warning = ramWarningMessage {
                Text(warning)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.priorityMediumInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LiviiSpacing.md)
            }

            modalProgressSection

            VStack(spacing: LiviiSpacing.xs) {
                primaryActionButton

                Button("Not now", action: onDismiss)
                    .font(.system(.subheadline, weight: .medium))
                    .foregroundStyle(LiviiColor.primaryInk.opacity(0.65))
                    .frame(minHeight: 44)
            }
            .padding(.horizontal, LiviiSpacing.lg)
            .padding(.bottom, LiviiSpacing.md)
        }
        .frame(maxWidth: .infinity)
        .background(LiviiColor.oledSurface.ignoresSafeArea())
    }

    private var orbState: LiviiAIOrbVisualState {
        switch downloadState {
        case .notDownloaded: return .idle
        case .downloading(let progress, _, _): return .downloading(progress: progress)
        case .paused(let progress): return .downloading(progress: progress)
        case .ready: return .completed
        case .failed: return .error
        }
    }

    private var headline: String {
        switch downloadState {
        case .notDownloaded: return "Set up private AI"
        case .downloading: return "Getting your assistant ready"
        case .paused: return "Download paused"
        case .ready: return "You’re all set"
        case .failed: return "Setup interrupted"
        }
    }

    private var subtitle: String {
        switch downloadState {
        case .notDownloaded:
            return "Download a one-time \(approximateSizeLabel) package so your plans, notes, "
                + "and photos stay 100% on your iPhone—even offline."
        case .downloading:
            return "You can keep using the app—your download continues safely in the background."
        case .paused(let progress):
            let pct = Int((progress * 100).rounded())
            return "Saved at \(pct)%. Resume whenever you’re back on Wi‑Fi."
        case .ready:
            return "Everything runs locally on your device. Ready whenever you want to clear your head."
        case .failed(let message):
            return message
        }
    }

    @ViewBuilder
    private var modalProgressSection: some View {
        if case .downloading(let progress, let written, let total) = downloadState {
            let clamped = min(1.0, max(0.0, progress))
            let pct = Int((clamped * 100).rounded())
            VStack(spacing: 8) {
                ProgressView(value: clamped)
                    .tint(LiviiColor.warmCream)
                HStack {
                    Text("\(pct)% complete")
                    Spacer()
                    Text(LiviiModelDownloadManager.formattedByteProgress(bytesWritten: written, totalBytes: total))
                        .monospacedDigit()
                }
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk.opacity(0.72))
            }
            .padding(.horizontal, LiviiSpacing.lg)
        }
    }

    private var primaryActionButton: some View {
        let config: (title: String, action: () -> Void) = {
            switch downloadState {
            case .notDownloaded: return ("Download (\(approximateSizeLabel))", onDownload)
            case .downloading: return ("Pause download", onPause)
            case .paused: return ("Resume download", onResume)
            case .ready: return ("Start planning", onDismiss)
            case .failed: return ("Try again", onRetry)
            }
        }()

        return Button(action: config.action) {
            Text(config.title)
                .font(.system(.headline, weight: .semibold))
                .foregroundStyle(LiviiColor.cosmicLatteInk)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 52)
                .background(LiviiColor.cosmicLatte, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Compact cosmic banner showing on-device setup progress, readiness, and device RAM guidance.
@MainActor
public struct LiviiModelStatusBannerView: View {
    public let downloadState: ModelDownloadState
    public let ramWarningMessage: String?
    public let modeLabel: String
    public let approximateSizeLabel: String
    public let onDownload: () -> Void
    public let onPause: () -> Void
    public let onResume: () -> Void
    public let onRetry: () -> Void

    public init(
        downloadState: ModelDownloadState,
        ramWarningMessage: String?,
        modeLabel: String = LiviiModelTier.compact2B.userFacingModeLabel,
        approximateSizeLabel: String = LiviiModelTier.compact2B.approximateSizeLabel,
        onDownload: @escaping () -> Void,
        onPause: @escaping () -> Void,
        onResume: @escaping () -> Void,
        onRetry: @escaping () -> Void
    ) {
        self.downloadState = downloadState
        self.ramWarningMessage = ramWarningMessage
        self.modeLabel = modeLabel
        self.approximateSizeLabel = approximateSizeLabel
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
            VStack(spacing: LiviiSpacing.xs) {
                if let warning = ramWarningMessage {
                    ramWarningPill(warning)
                }
                downloadStateCard
            }
            .padding(.horizontal, LiviiSpacing.md)
            .padding(.bottom, LiviiSpacing.xs)
        }
    }
}

private extension LiviiModelStatusBannerView {
    var amberTint: Color {
        LiviiColor.priorityMediumInk
    }

    var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
    }

    func ramWarningPill(_ message: String) -> some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(amberTint)
                .accessibilityHidden(true)

            Text(message)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
                .lineLimit(2)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, LiviiSpacing.sm)
        .padding(.vertical, LiviiSpacing.xs)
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
                    tint: LiviiColor.warmCream,
                    title: "Enable private on-device AI (\(approximateSizeLabel))",
                    buttonTitle: "Set up",
                    accessibilityHint: "Downloads the private assistant to your device"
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
                    title: "Setup paused at \(pct)%",
                    buttonTitle: "Resume",
                    accessibilityHint: "Resumes downloading the private assistant"
                ),
                action: onResume
            )
        case .failed(let message):
            actionRow(
                ActionRowContent(
                    icon: "exclamationmark.circle.fill",
                    tint: LiviiColor.destructive,
                    title: message,
                    buttonTitle: "Retry",
                    accessibilityHint: "Retries downloading the private assistant"
                ),
                action: onRetry
            )
        case .ready:
            readyBadge
        }
    }

    func actionRow(_ content: ActionRowContent, action: @escaping () -> Void) -> some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: content.icon)
                .font(.system(.subheadline, weight: .semibold))
                .foregroundStyle(content.tint)
                .accessibilityHidden(true)

            Text(content.title)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)
                .lineLimit(2)

            Spacer(minLength: LiviiSpacing.xs)

            capsuleButton(
                title: content.buttonTitle,
                tint: content.tint,
                hint: content.accessibilityHint,
                action: action
            )
        }
        .padding(.horizontal, LiviiSpacing.sm)
        .padding(.vertical, 6)
        .background(LiviiColor.elevatedSurface, in: cardShape)
        .overlay(cardShape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
    }

    func downloadingCard(progress: Double, bytesWritten: Int64, totalBytes: Int64) -> some View {
        let clamped = min(1.0, max(0.0, progress))
        let pct = Int((clamped * 100).rounded())
        let byteText = LiviiModelDownloadManager.formattedByteProgress(
            bytesWritten: bytesWritten,
            totalBytes: totalBytes
        )

        return HStack(spacing: LiviiSpacing.xs) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: LiviiSpacing.xs) {
                    Text("Preparing private AI • \(pct)%")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.primaryInk)
                    Spacer(minLength: 0)
                    Text(byteText)
                        .font(LiviiTypography.caption.monospacedDigit())
                        .foregroundStyle(LiviiColor.secondaryInk)
                }

                ProgressView(value: clamped)
                    .tint(LiviiColor.warmCream)
            }

            capsuleButton(
                title: "Pause",
                tint: LiviiColor.warmCream,
                hint: "Pauses the private assistant download",
                action: onPause
            )
        }
        .padding(.horizontal, LiviiSpacing.sm)
        .padding(.vertical, LiviiSpacing.xs)
        .background(LiviiColor.elevatedSurface, in: cardShape)
        .overlay(cardShape.strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1))
    }

    var readyBadge: some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(.caption, weight: .semibold))
                .foregroundStyle(LiviiColor.success)
                .accessibilityHidden(true)

            Text("Livii is ready on your device • \(modeLabel)")
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, LiviiSpacing.sm)
        .padding(.vertical, LiviiSpacing.xs)
        .background(LiviiColor.elevatedSurface, in: cardShape)
        .overlay(cardShape.strokeBorder(LiviiColor.success.opacity(0.32), lineWidth: 1))
    }

    func capsuleButton(
        title: String,
        tint: Color,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(LiviiTypography.caption.weight(.semibold))
                .foregroundStyle(LiviiColor.invertedInk)
                .padding(.horizontal, LiviiSpacing.sm)
                .frame(minHeight: 36)
                .background(tint, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint(hint)
    }
}
