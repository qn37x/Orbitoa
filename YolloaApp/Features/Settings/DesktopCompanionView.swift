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
            VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                DesktopBrowserPreviewCard(reduceTransparency: reduceTransparency)
                pairingCodeCard
                feedbackSection
                manualVerifyCard
                setupGuideCard
            }
            .padding(YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .navigationTitle("Desktop Companion")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension DesktopCompanionView {
    var pairingCodeCard: some View {
        let session = activeViewModel.desktopSession
        let remaining = DesktopPairingEngine.remainingMinutes(for: session)
        let isExpired = session.isExpired()

        return VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            HStack {
                Text("ACTIVE PAIRING CODE")
                    .font(YolloaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(YolloaColor.secondaryInk)

                Spacer()

                Text(isExpired ? "Expired" : "Expires in \(remaining)m")
                    .font(YolloaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(isExpired ? YolloaColor.destructive : YolloaColor.success)
                    .padding(.horizontal, YolloaSpacing.xs)
                    .padding(.vertical, 4)
                    .background(
                        (isExpired ? YolloaColor.destructive : YolloaColor.success).opacity(0.14),
                        in: Capsule()
                    )
            }

            Text(session.code)
                .font(YolloaTypography.timerDigits)
                .tracking(3)
                .foregroundStyle(YolloaColor.primaryInk)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, YolloaSpacing.sm)
                .background(
                    YolloaColor.lavenderSurface,
                    in: RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous)
                )
                .accessibilityLabel("Pairing code \(session.code)")

            Text(session.pairURL.absoluteString)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: YolloaSpacing.sm) {
                YolloaPrimaryButton(
                    title: "Generate New Code",
                    trailingSystemImage: "arrow.clockwise"
                ) {
                    generateNewCode()
                }
                .accessibilityHint("Creates a fresh 15-minute desktop pairing code")
            }

            YolloaSecondaryButton(
                title: "Copy Link",
                leadingSystemImage: "link"
            ) {
                copyPairingLink(session.pairURL)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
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
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("Verify Entered Code")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            Text("Check a code shown on your desktop browser against this session.")
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.secondaryInk)

            HStack(spacing: YolloaSpacing.xs) {
                TextField("ABC-234", text: $codeDraft)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, YolloaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        YolloaColor.canvas,
                        in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                            .strokeBorder(YolloaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Enter pairing code")

                Button("Verify") {
                    copiedFeedback = nil
                    activeViewModel.verifyEnteredPairingCode(codeDraft)
                }
                .font(YolloaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(YolloaColor.invertedInk)
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 44)
                .background(YolloaColor.periwinkleAccent, in: Capsule())
                .buttonStyle(.plain)
                .accessibilityLabel("Verify pairing code")
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    var setupGuideCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("3-Step Desktop Setup")
                .font(YolloaTypography.cardTitle)
                .foregroundStyle(YolloaColor.primaryInk)

            guideRow(
                step: "1",
                text: "Open app.yolloa.demo in any desktop browser on Mac, Windows, or Linux."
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
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    func guideRow(step: String, text: String) -> some View {
        HStack(alignment: .top, spacing: YolloaSpacing.sm) {
            Text(step)
                .font(YolloaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(YolloaColor.periwinkleAccent)
                .frame(width: 24, height: 24)
                .background(YolloaColor.lavenderSurface, in: Circle())
                .accessibilityHidden(true)

            Text(text)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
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

/// Editorial desktop browser illustration card showcasing Yolloa Web side-by-side planning.
public struct DesktopBrowserPreviewCard: View {
    public let reduceTransparency: Bool

    public init(reduceTransparency: Bool) {
        self.reduceTransparency = reduceTransparency
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            browserMockWindow

            VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
                Text("View Yolloa on Desktop")
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text(
                    "Draft big projects with your keyboard, see your full week timeline, "
                        + "and keep visual timers within view beside your work."
                )
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(YolloaSpacing.md)
        .background(
            reduceTransparency ? YolloaColor.elevatedSurface : YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                .strokeBorder(YolloaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    private var browserMockWindow: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: 6) {
                Circle().fill(YolloaColor.hex("#FF6B7B")).frame(width: 8, height: 8)
                Circle().fill(YolloaColor.hex("#FFD166")).frame(width: 8, height: 8)
                Circle().fill(YolloaColor.hex("#47C983")).frame(width: 8, height: 8)

                Spacer(minLength: YolloaSpacing.xs)

                Text("app.yolloa.demo")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(YolloaColor.secondaryInk)
                    .padding(.horizontal, YolloaSpacing.xs)
                    .padding(.vertical, 3)
                    .background(YolloaColor.canvas, in: Capsule())

                Spacer(minLength: YolloaSpacing.xs)
            }

            HStack(spacing: YolloaSpacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    previewRow(emoji: "☀️", title: "Morning Launch", color: .peach)
                    previewRow(emoji: "🧠", title: "Deep Work Block", color: .lavender)
                    previewRow(emoji: "🥗", title: "Midday Reset", color: .sage)
                }

                VStack(spacing: 6) {
                    YolloaOrbMascotView(mood: .happy, size: 36)
                    Text("25:00")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(YolloaColor.primaryInk)
                }
                .padding(YolloaSpacing.sm)
                .background(YolloaColor.lavenderSurface, in: RoundedRectangle(cornerRadius: YolloaRadius.sm))
            }
        }
        .padding(YolloaSpacing.sm)
        .background(
            YolloaColor.elevatedSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: YolloaRadius.md, style: .continuous)
                .strokeBorder(YolloaColor.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of Yolloa Desktop web workspace")
    }

    private func previewRow(emoji: String, title: String, color: YolloaBadgeColor) -> some View {
        HStack(spacing: 6) {
            YolloaIconBadge(icon: emoji, color: color, size: 24)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(YolloaColor.primaryInk)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(YolloaColor.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
