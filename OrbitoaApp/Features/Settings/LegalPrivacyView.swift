import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Legal, Privacy, Data Safety, and Licensing disclosure view (UILand Flow #33).
public struct LegalPrivacyView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var selectedKind: LegalDocumentKind
    @State private var copiedMessage: String?

    public init(initialKind: LegalDocumentKind = .privacyPolicy) {
        _selectedKind = State(initialValue: initialKind)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                localFirstHeroCard
                documentPills
                documentHeader
                sectionsStack
                copySummaryButton
            }
            .padding(OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .navigationTitle("Privacy & Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension LegalPrivacyView {
    var localFirstHeroCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                OrbitoaIconBadge(
                    icon: "lock.shield.fill",
                    isSystemImage: true,
                    color: .mint,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Local-First by Design")
                        .font(OrbitoaTypography.editorialHeadline)
                        .foregroundStyle(OrbitoaColor.primaryInk)

                    Text("Your plans stay on your device — never sold or tracked.")
                        .font(OrbitoaTypography.caption)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }

            HStack(spacing: OrbitoaSpacing.xs) {
                highlightPill(title: "On-Device SwiftData", systemImage: "internaldrive")
                highlightPill(title: "Zero Ad Trackers", systemImage: "eye.slash")
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? OrbitoaColor.elevatedSurface : OrbitoaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: OrbitoaRadius.card, style: .continuous)
                .strokeBorder(OrbitoaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    func highlightPill(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(OrbitoaTypography.caption)
            .fontWeight(.semibold)
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, OrbitoaSpacing.sm)
            .padding(.vertical, 6)
            .background(OrbitoaColor.elevatedSurface, in: Capsule())
    }

    var documentPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: OrbitoaSpacing.xs) {
                ForEach(LegalDocumentKind.allCases) { kind in
                    let isSelected = kind == selectedKind
                    Button {
                        selectKind(kind)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: kind.systemImage)
                                .font(.caption)
                                .accessibilityHidden(true)
                            Text(kind.title)
                                .font(OrbitoaTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                        .padding(.horizontal, OrbitoaSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? OrbitoaColor.periwinkleAccent : OrbitoaColor.elevatedSurface
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                isSelected ? Color.clear : OrbitoaColor.divider,
                                lineWidth: 1
                            )
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(kind.title)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
    }

    var documentHeader: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xxs) {
            HStack {
                Text(selectedKind.title)
                    .font(OrbitoaTypography.editorialHeadline)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                Spacer()
                Text(selectedKind.lastUpdated)
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.tertiaryInk)
            }

            Text(selectedKind.subtitle)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var sectionsStack: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            ForEach(selectedKind.sections) { section in
                VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                    HStack(spacing: OrbitoaSpacing.xs) {
                        Text(section.heading)
                            .font(OrbitoaTypography.cardTitle)
                            .foregroundStyle(OrbitoaColor.primaryInk)

                        Spacer(minLength: OrbitoaSpacing.xs)

                        if let badge = section.badgeText, !badge.isEmpty {
                            Text(badge)
                                .font(OrbitoaTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(OrbitoaColor.periwinkleAccent)
                                .padding(.horizontal, OrbitoaSpacing.xs)
                                .padding(.vertical, 3)
                                .background(OrbitoaColor.lavenderSurface, in: Capsule())
                        }
                    }

                    Text(section.body)
                        .font(OrbitoaTypography.cardSubtitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(OrbitoaSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .orbitoaCardStyle()
                .accessibilityElement(children: .combine)
            }
        }
    }

    var copySummaryButton: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
            OrbitoaSecondaryButton(
                title: "Copy \(selectedKind.title) Summary",
                leadingSystemImage: "doc.on.doc"
            ) {
                copyCurrentDocumentSummary()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let copiedMessage {
                SettingsFeedbackBanner(text: copiedMessage, isError: false)
                    .orbitoaAutoDismiss(id: copiedMessage, after: .seconds(3.5)) {
                        self.copiedMessage = nil
                    }
            }
        }
    }

    func selectKind(_ kind: LegalDocumentKind) {
        copiedMessage = nil
        if reduceMotion {
            selectedKind = kind
        } else {
            withAnimation(.snappy(duration: 0.2)) {
                selectedKind = kind
            }
        }
    }

    func copyCurrentDocumentSummary() {
        let body = selectedKind.sections
            .map { "\($0.heading): \($0.body)" }
            .joined(separator: "\n\n")
        let fullText = "\(selectedKind.title) (\(selectedKind.lastUpdated))\n\n\(body)"
        #if canImport(UIKit)
        UIPasteboard.general.string = fullText
        #endif
        copiedMessage = "Copied \(selectedKind.title) summary to clipboard."
    }
}
