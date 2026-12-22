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
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                DesktopBrowserPreviewCard(reduceTransparency: reduceTransparency)
                pairingCodeCard
                feedbackSection
                manualVerifyCard
                setupGuideCard
            }
            .padding(NebliiSpacing.md)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .navigationTitle("Desktop Companion")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension DesktopCompanionView {
    var pairingCodeCard: some View {
        let session = activeViewModel.desktopSession
        let remaining = DesktopPairingEngine.remainingMinutes(for: session)
        let isExpired = session.isExpired()

        return VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            HStack {
                Text("ACTIVE PAIRING CODE")
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.secondaryInk)

                Spacer()

                Text(isExpired ? "Expired" : "Expires in \(remaining)m")
                    .font(NebliiTypography.caption)
                    .fontWeight(.bold)
                    .foregroundStyle(isExpired ? NebliiColor.destructive : NebliiColor.success)
                    .padding(.horizontal, NebliiSpacing.xs)
                    .padding(.vertical, 4)
                    .background(
                        (isExpired ? NebliiColor.destructive : NebliiColor.success).opacity(0.14),
                        in: Capsule()
                    )
            }

            Text(session.code)
                .font(NebliiTypography.timerDigits)
                .tracking(3)
                .foregroundStyle(NebliiColor.primaryInk)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, NebliiSpacing.sm)
                .background(
                    NebliiColor.lavenderSurface,
                    in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                )
                .accessibilityLabel("Pairing code \(session.code)")

            Text(session.pairURL.absoluteString)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)
                .lineLimit(1)
                .truncationMode(.middle)

            HStack(spacing: NebliiSpacing.sm) {
                NebliiPrimaryButton(
                    title: "Generate New Code",
                    trailingSystemImage: "arrow.clockwise"
                ) {
                    generateNewCode()
                }
                .accessibilityHint("Creates a fresh 15-minute desktop pairing code")
            }

            NebliiSecondaryButton(
                title: "Copy Link",
                leadingSystemImage: "link"
            ) {
                copyPairingLink(session.pairURL)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    @ViewBuilder
    var feedbackSection: some View {
        if let error = activeViewModel.errorMessage, !error.isEmpty {
            SettingsFeedbackBanner(text: error, isError: true)
                .nebliiAutoDismiss(id: "err-\(error)", after: .seconds(4.5)) {
                    activeViewModel.errorMessage = nil
                }
        } else if let copiedFeedback, !copiedFeedback.isEmpty {
            SettingsFeedbackBanner(text: copiedFeedback, isError: false)
                .nebliiAutoDismiss(id: "copy-\(copiedFeedback)", after: .seconds(3.5)) {
                    self.copiedFeedback = nil
                }
        } else if let status = activeViewModel.statusMessage, !status.isEmpty {
            SettingsFeedbackBanner(text: status, isError: false)
                .nebliiAutoDismiss(id: "status-\(status)", after: .seconds(3.5)) {
                    activeViewModel.statusMessage = nil
                }
        }
    }

    var manualVerifyCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("Verify Entered Code")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            Text("Check a code shown on your desktop browser against this session.")
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.secondaryInk)

            HStack(spacing: NebliiSpacing.xs) {
                TextField("ABC-234", text: $codeDraft)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding(.horizontal, NebliiSpacing.sm)
                    .frame(minHeight: 44)
                    .background(
                        NebliiColor.canvas,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Enter pairing code")

                Button("Verify") {
                    copiedFeedback = nil
                    activeViewModel.verifyEnteredPairingCode(codeDraft)
                }
                .font(NebliiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(NebliiColor.invertedInk)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(minHeight: 44)
                .background(NebliiColor.periwinkleAccent, in: Capsule())
                .buttonStyle(.plain)
                .accessibilityLabel("Verify pairing code")
            }
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    var setupGuideCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("3-Step Desktop Setup")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            guideRow(
                step: "1",
                text: "Open app.neblii.demo in any desktop browser on Mac, Windows, or Linux."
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
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    func guideRow(step: String, text: String) -> some View {
        HStack(alignment: .top, spacing: NebliiSpacing.sm) {
            Text(step)
                .font(NebliiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(NebliiColor.periwinkleAccent)
                .frame(width: 24, height: 24)
                .background(NebliiColor.lavenderSurface, in: Circle())
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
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

/// Editorial desktop browser illustration card showcasing Neblii Web side-by-side planning.
public struct DesktopBrowserPreviewCard: View {
    public let reduceTransparency: Bool

    public init(reduceTransparency: Bool) {
        self.reduceTransparency = reduceTransparency
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            browserMockWindow

            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text("View Neblii on Desktop")
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text(
                    "Draft big projects with your keyboard, see your full week timeline, "
                        + "and keep visual timers within view beside your work."
                )
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(NebliiSpacing.md)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : NebliiColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                .strokeBorder(NebliiColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    private var browserMockWindow: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: 6) {
                Circle().fill(NebliiColor.hex("#FF6B7B")).frame(width: 8, height: 8)
                Circle().fill(NebliiColor.hex("#FFD166")).frame(width: 8, height: 8)
                Circle().fill(NebliiColor.hex("#47C983")).frame(width: 8, height: 8)

                Spacer(minLength: NebliiSpacing.xs)

                Text("app.neblii.demo")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .padding(.horizontal, NebliiSpacing.xs)
                    .padding(.vertical, 3)
                    .background(NebliiColor.canvas, in: Capsule())

                Spacer(minLength: NebliiSpacing.xs)
            }

            HStack(spacing: NebliiSpacing.sm) {
                VStack(alignment: .leading, spacing: 6) {
                    previewRow(emoji: "☀️", title: "Morning Launch", color: .peach)
                    previewRow(emoji: "🧠", title: "Deep Work Block", color: .lavender)
                    previewRow(emoji: "🥗", title: "Midday Reset", color: .sage)
                }

                VStack(spacing: 6) {
                    NebliiOrbMascotView(mood: .happy, size: 36)
                    Text("25:00")
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(NebliiColor.primaryInk)
                }
                .padding(NebliiSpacing.sm)
                .background(NebliiColor.lavenderSurface, in: RoundedRectangle(cornerRadius: NebliiRadius.sm))
            }
        }
        .padding(NebliiSpacing.sm)
        .background(
            NebliiColor.elevatedSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.md, style: .continuous)
                .strokeBorder(NebliiColor.divider, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Preview of Neblii Desktop web workspace")
    }

    private func previewRow(emoji: String, title: String, color: NebliiBadgeColor) -> some View {
        HStack(spacing: 6) {
            NebliiIconBadge(icon: emoji, color: color, size: 24)
            Text(title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(NebliiColor.primaryInk)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(NebliiColor.canvas, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
