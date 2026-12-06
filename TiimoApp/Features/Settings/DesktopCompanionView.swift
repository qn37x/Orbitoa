import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Desktop web companion pairing and preview screen (UILand Flow #34).
public struct DesktopCompanionView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var fallbackViewModel: SettingsViewModel?
    @State private var codeDraft: String = ""
    @State private var copiedFeedback: String?
    private let injectedViewModel: SettingsViewModel?

    public init(viewModel: SettingsViewModel? = nil) {
        self.injectedViewModel = viewModel
        _fallbackViewModel = State(initialValue: viewModel == nil ? SettingsViewModel() : nil)
    }

    private var activeViewModel: SettingsViewModel {
        if let injectedViewModel {
            return injectedViewModel
        }
        if let fallbackViewModel {
            return fallbackViewModel
        }
        return SettingsViewModel()
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                DesktopBrowserPreviewCard(reduceTransparency: reduceTransparency)
                pairingCodeCard
                feedbackSection
                manualVerifyCard
                setupGuideCard
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .navigationTitle("Desktop Companion")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension DesktopCompanionView {
    var pairingCodeCard: some View {
        let session = activeViewModel.desktopSession
        let remaining = DesktopPairingEngine.remainingMinutes(for: session)
        let isExpired = session.isExpired()

        return VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            HStack {
                Text("ACTIVE PAIRING CODE")
                    .font(TiimoTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(TiimoColor.secondaryInk)

                Spacer()

                Text(isExpired ? "Expired" : "Expires in \(remaining)m")
                    .font(TiimoTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(isExpired ? TiimoColor.destructive : TiimoColor.success)
                    .padding(.horizontal, TiimoSpacing.xs)
                    .padding(.vertical, 4)
                    .background(
                        (isExpired ? TiimoColor.destructive : TiimoColor.success).opacity(0.14),
                        in: Capsule()
                    )
            }

            Text(session.code)
                .font(TiimoTypography.timerDigits)
                .tracking(3)
                .foregroundStyle(TiimoColor.primaryInk)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, TiimoSpacing.sm)
                .background(
                    TiimoColor.lavenderSurface,
                    in: RoundedRectangle(cornerRadius: TiimoRadius.md, style: .continuous)
                )
                .accessibilityLabel("Pairing code \(session.code)")

            Text(session.pairURL.absoluteString)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.secondaryInk)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: TiimoSpacing.sm) {
                TiimoPrimaryButton(
                    title: "Generate New Code",
                    trailingSystemImage: "arrow.clockwise"
                ) {
                    generateNewCode()
                }
                .accessibilityHint("Creates a fresh 15-minute desktop pairing code")
            }

            TiimoSecondaryButton(
                title: "Copy Link",
                leadingSystemImage: "link"
            ) {
                copyPairingLink(session.pairURL)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    @ViewBuilder
    var feedbackSection: some View {
        if let error = activeViewModel.errorMessage, !error.isEmpty {
            SettingsFeedbackBanner(text: error, isError: true)
        } else if let copiedFeedback, !copiedFeedback.isEmpty {
            SettingsFeedbackBanner(text: copiedFeedback, isError: false)
        } else if let status = activeViewModel.statusMessage, !status.isEmpty {
            SettingsFeedbackBanner(text: status, isError: false)
        }
    }

    var manualVerifyCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("Verify Entered Code")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            Text("Check a code shown on your desktop browser against this session.")
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.secondaryInk)

            HStack(spacing: TiimoSpacing.xs) {
                TextField("ABC-234", text: $codeDraft)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, TiimoSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        TiimoColor.canvas,
                        in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                            .strokeBorder(TiimoColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Enter pairing code")

                Button("Verify") {
                    copiedFeedback = nil
                    activeViewModel.verifyEnteredPairingCode(codeDraft)
                }
                .font(TiimoTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(TiimoColor.invertedInk)
                .padding(.horizontal, TiimoSpacing.md)
                .frame(minHeight: 44)
                .background(TiimoColor.periwinkleAccent, in: Capsule())
                .buttonStyle(.plain)
                .accessibilityLabel("Verify pairing code")
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    var setupGuideCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("3-Step Desktop Setup")
                .font(TiimoTypography.cardTitle)
                .foregroundStyle(TiimoColor.primaryInk)

            guideRow(
                step: "1",
                text: "Open app.tiimo.demo in any desktop browser on Mac, Windows, or Linux."
            )
            guideRow(
                step: "2",
                text: "Enter the 6-character pairing code above or open your copied pairing link."
            )
            guideRow(
                step: "3",
                text: "Plan your week on a larger screen while timers stay synced on iPhone."
            )
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    func guideRow(step: String, text: String) -> some View {
        HStack(alignment: .top, spacing: TiimoSpacing.sm) {
            Text(step)
                .font(TiimoTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(TiimoColor.periwinkleAccent)
                .frame(width: 24, height: 24)
                .background(TiimoColor.lavenderSurface, in: Circle())
                .accessibilityHidden(true)

            Text(text)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    func generateNewCode() {
        copiedFeedback = nil
        if reduceMotion {
            activeViewModel.generateDesktopPairingSession()
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                activeViewModel.generateDesktopPairingSession()
            }
        }
    }

    func copyPairingLink(_ url: URL) {
        #if canImport(UIKit)
        UIPasteboard.general.string = url.absoluteString
        #endif
        copiedFeedback = "Copied desktop pairing link to clipboard."
    }
}

/// Editorial desktop browser illustration card showcasing Tiimo Web side-by-side planning.
public struct DesktopBrowserPreviewCard: View {
    public let reduceTransparency: Bool

    public init(reduceTransparency: Bool) {
        self.reduceTransparency = reduceTransparency
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            browserMockWindow

            VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
                Text("View Tiimo on Desktop")
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text(
                    "Draft big projects with your keyboard, see your full week timeline, "
                        + "and keep visual timers within view beside your work."
                )
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(TiimoSpacing.md)
        .background(
            reduceTransparency ? TiimoColor.elevatedSurface : TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                .strokeBorder(TiimoColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    private var browserMockWindow: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack(spacing: 6) {
                Circle().fill(TiimoColor.hex("#FF6B7B")).frame(width: 8, height: 8)
                Circle().fill(TiimoColor.hex("#FFD166")).frame(width: 8, height: 8)
                Circle().fill(TiimoColor.hex("#47C983")).frame(width: 8, height: 8)

                Spacer(minLength: TiimoSpacing.xs)

                Text("app.tiimo.demo")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(TiimoColor.secondaryInk)
                    .padding(.horizontal, TiimoSpacing.xs)
                    .padding(.vertical, 3)
                    .background(TiimoColor.canvas, in: Capsule())

                Spacer(minLength: TiimoSpacing.xs)
            }

            HStack(spacing: TiimoSpacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    previewRow(emoji: "☀️", title: "Morning Launch", color: .peach)
                    previewRow(emoji: "🧠", title: "Deep Work Block", color: .lavender)
                    previewRow(emoji: "🥗", title: "Midday Reset", color: .sage)
                }

                VStack(spacing: 6) {
                    TiimoOrbMascotView(mood: .happy, size: 36)
                    Text("25:00")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(TiimoColor.primaryInk)
                }
                .padding(TiimoSpacing.sm)
                .background(TiimoColor.lavenderSurface, in: RoundedRectangle(cornerRadius: TiimoRadius.sm))
            }
        }
        .padding(TiimoSpacing.sm)
        .background(
            TiimoColor.elevatedSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.md, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TiimoRadius.md, style: .continuous)
                .strokeBorder(TiimoColor.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of Tiimo Desktop web workspace")
    }

    private func previewRow(emoji: String, title: String, color: TiimoBadgeColor) -> some View {
        HStack(spacing: 6) {
            TiimoIconBadge(icon: emoji, color: color, size: 24)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(TiimoColor.primaryInk)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(TiimoColor.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
