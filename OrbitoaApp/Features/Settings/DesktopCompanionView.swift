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
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                DesktopBrowserPreviewCard(reduceTransparency: reduceTransparency)
                pairingCodeCard
                feedbackSection
                manualVerifyCard
                setupGuideCard
            }
            .padding(OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle("Desktop Companion")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension DesktopCompanionView {
    var pairingCodeCard: some View {
        let session = activeViewModel.desktopSession
        let remaining = DesktopPairingEngine.remainingMinutes(for: session)
        let isExpired = session.isExpired()

        return VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            HStack {
                Text("ACTIVE PAIRING CODE")
                    .font(OrbitoaTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                Spacer()

                Text(isExpired ? "Expired" : "Expires in \(remaining)m")
                    .font(OrbitoaTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(isExpired ? OrbitoaColor.destructive : OrbitoaColor.success)
                    .padding(.horizontal, OrbitoaSpacing.xs)
                    .padding(.vertical, 4)
                    .background(
                        (isExpired ? OrbitoaColor.destructive : OrbitoaColor.success).opacity(0.14),
                        in: Capsule()
                    )
            }

            Text(session.code)
                .font(OrbitoaTypography.timerDigits)
                .tracking(3)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, OrbitoaSpacing.sm)
                .background(
                    OrbitoaColor.lavenderSurface,
                    in: RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                )
                .accessibilityLabel("Pairing code \(session.code)")

            Text(session.pairURL.absoluteString)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaPrimaryButton(
                    title: "Generate New Code",
                    trailingSystemImage: "arrow.clockwise"
                ) {
                    generateNewCode()
                }
                .accessibilityHint("Creates a fresh 15-minute desktop pairing code")
            }

            OrbitoaSecondaryButton(
                title: "Copy Link",
                leadingSystemImage: "link"
            ) {
                copyPairingLink(session.pairURL)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    @ViewBuilder
    var feedbackSection: some View {
        if let error = activeViewModel.errorMessage, !error.isEmpty {
            SettingsFeedbackBanner(text: error, isError: true)
                .orbitoaAutoDismiss(id: "err-\(error)", after: .seconds(4.5)) {
                    activeViewModel.errorMessage = nil
                }
        } else if let copiedFeedback, !copiedFeedback.isEmpty {
            SettingsFeedbackBanner(text: copiedFeedback, isError: false)
                .orbitoaAutoDismiss(id: "copy-\(copiedFeedback)", after: .seconds(3.5)) {
                    self.copiedFeedback = nil
                }
        } else if let status = activeViewModel.statusMessage, !status.isEmpty {
            SettingsFeedbackBanner(text: status, isError: false)
                .orbitoaAutoDismiss(id: "status-\(status)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }

    var manualVerifyCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("Verify Entered Code")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            Text("Check a code shown on your desktop browser against this session.")
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            HStack(spacing: OrbitoaSpacing.xs) {
                TextField("ABC-234", text: $codeDraft)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, OrbitoaSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        OrbitoaColor.canvas,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Enter pairing code")

                Button("Verify") {
                    copiedFeedback = nil
                    activeViewModel.verifyEnteredPairingCode(codeDraft)
                }
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(OrbitoaColor.invertedInk)
                .padding(.horizontal, OrbitoaSpacing.md)
                .frame(minHeight: 44)
                .background(OrbitoaColor.periwinkleAccent, in: Capsule())
                .buttonStyle(.plain)
                .accessibilityLabel("Verify pairing code")
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    var setupGuideCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("3-Step Desktop Setup")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)

            guideRow(
                step: "1",
                text: "Open app.orbitoa.demo in any desktop browser on Mac, Windows, or Linux."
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
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    func guideRow(step: String, text: String) -> some View {
        HStack(alignment: .top, spacing: OrbitoaSpacing.sm) {
            Text(step)
                .font(OrbitoaTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                .frame(width: 24, height: 24)
                .background(OrbitoaColor.lavenderSurface, in: Circle())
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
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

/// Editorial desktop browser illustration card showcasing Orbitoa Web side-by-side planning.
public struct DesktopBrowserPreviewCard: View {
    public let reduceTransparency: Bool

    public init(reduceTransparency: Bool) {
        self.reduceTransparency = reduceTransparency
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            browserMockWindow

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
                Text("View Orbitoa on Desktop")
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text(
                    "Draft big projects with your keyboard, see your full week timeline, "
                        + "and keep visual timers within view beside your work."
                )
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(OrbitoaSpacing.md)
        .background(
            reduceTransparency ? OrbitoaColor.elevatedSurface : OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                .strokeBorder(OrbitoaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    private var browserMockWindow: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: 6) {
                Circle().fill(OrbitoaColor.hex("#FF6B7B")).frame(width: 8, height: 8)
                Circle().fill(OrbitoaColor.hex("#FFD166")).frame(width: 8, height: 8)
                Circle().fill(OrbitoaColor.hex("#47C983")).frame(width: 8, height: 8)

                Spacer(minLength: OrbitoaSpacing.xs)

                Text("app.orbitoa.demo")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(OrbitoaColor.secondaryInk)
                    .padding(.horizontal, OrbitoaSpacing.xs)
                    .padding(.vertical, 3)
                    .background(OrbitoaColor.canvas, in: Capsule())

                Spacer(minLength: OrbitoaSpacing.xs)
            }

            HStack(spacing: OrbitoaSpacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    previewRow(emoji: "☀️", title: "Morning Launch", color: .peach)
                    previewRow(emoji: "🧠", title: "Deep Work Block", color: .lavender)
                    previewRow(emoji: "🥗", title: "Midday Reset", color: .sage)
                }

                VStack(spacing: 6) {
                    OrbitoaOrbMascotView(mood: .happy, size: 36)
                    Text("25:00")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }
                .padding(OrbitoaSpacing.sm)
                .background(OrbitoaColor.lavenderSurface, in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm))
            }
        }
        .padding(OrbitoaSpacing.sm)
        .background(
            OrbitoaColor.elevatedSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.md, style: .continuous)
                .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of Orbitoa Desktop web workspace")
    }

    private func previewRow(emoji: String, title: String, color: OrbitoaBadgeColor) -> some View {
        HStack(spacing: 6) {
            OrbitoaIconBadge(icon: emoji, color: color, size: 24)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(OrbitoaColor.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
