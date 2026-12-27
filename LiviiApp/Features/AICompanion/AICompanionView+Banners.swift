import SwiftUI

/// Compact iOS 26 Liquid Glass status/error pill used above the AI Companion composer.
struct AICompanionStatusBannerPill: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let text: String
    let icon: String
    let tint: Color

    var body: some View {
        HStack(spacing: LiviiSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(
                    Circle().fill(reduceTransparency ? LiviiColor.oledElevated : tint.opacity(0.16))
                )
                .accessibilityHidden(true)

            Text(text)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.primaryInk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, LiviiSpacing.sm)
        .padding(.vertical, LiviiSpacing.xs)
        .background(
            reduceTransparency ? LiviiColor.elevatedSurface : .clear,
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
        .glassEffect(
            reduceTransparency ? .identity : .regular,
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
        )
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.top, LiviiSpacing.xs)
    }
}

extension AICompanionView {
    @ViewBuilder
    var statusBannerSection: some View {
        if let errorText = activeViewModel.voiceErrorMessage {
            let isVoiceIssue = errorText.localizedCaseInsensitiveContains("mic")
                || errorText.localizedCaseInsensitiveContains("voice")
                || errorText.localizedCaseInsensitiveContains("speech")
            let errorIcon = isVoiceIssue ? "mic.slash.fill" : "exclamationmark.circle.fill"
            AICompanionStatusBannerPill(text: errorText, icon: errorIcon, tint: LiviiColor.destructive)
                .liviiAutoDismiss(id: "voice-\(errorText)", after: .seconds(4.5)) {
                    activeViewModel.voiceErrorMessage = nil
                }
        } else if let mediaError = activeViewModel.companionService.mediaErrorMessage {
            AICompanionStatusBannerPill(
                text: mediaError,
                icon: "exclamationmark.circle.fill",
                tint: LiviiColor.destructive
            )
            .liviiAutoDismiss(id: "media-\(mediaError)", after: .seconds(4.5)) {
                activeViewModel.companionService.clearMediaError()
            }
        } else if let statusText = activeViewModel.statusMessage {
            AICompanionStatusBannerPill(text: statusText, icon: "checkmark.circle.fill", tint: LiviiColor.success)
                .liviiAutoDismiss(id: "status-\(statusText)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }
}
