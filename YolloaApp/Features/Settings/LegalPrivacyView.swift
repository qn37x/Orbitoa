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
            VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                localFirstHeroCard
                documentPills
                documentHeader
                sectionsStack
                copySummaryButton
            }
            .padding(YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .navigationTitle("Privacy & Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension LegalPrivacyView {
    var localFirstHeroCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            HStack(spacing: YolloaSpacing.sm) {
                YolloaIconBadge(
                    icon: "lock.shield.fill",
                    isSystemImage: true,
                    color: .mint,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Local-First by Design")
                        .font(YolloaTypography.editorialHeadline)
                        .foregroundStyle(YolloaColor.primaryInk)

                    Text("Your plans stay on your device — never sold or tracked.")
                        .font(YolloaTypography.caption)
                        .foregroundStyle(YolloaColor.secondaryInk)
                }
            }

            HStack(spacing: YolloaSpacing.xs) {
                highlightPill(title: "On-Device SwiftData", systemImage: "internaldrive")
                highlightPill(title: "Zero Ad Trackers", systemImage: "eye.slash")
            }
        }
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? YolloaColor.elevatedSurface : YolloaColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: YolloaRadius.card, style: .continuous)
                .strokeBorder(YolloaColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    func highlightPill(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(YolloaTypography.caption)
            .fontWeight(.semibold)
            .foregroundStyle(YolloaColor.primaryInk)
            .padding(.horizontal, YolloaSpacing.sm)
            .padding(.vertical, 6)
            .background(YolloaColor.elevatedSurface, in: Capsule())
    }

    var documentPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: YolloaSpacing.xs) {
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
                                .font(YolloaTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                        .padding(.horizontal, YolloaSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? YolloaColor.periwinkleAccent : YolloaColor.elevatedSurface
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                isSelected ? Color.clear : YolloaColor.divider,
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
        VStack(alignment: .leading, spacing: YolloaSpacing.xxs) {
            HStack {
                Text(selectedKind.title)
                    .font(YolloaTypography.editorialHeadline)
                    .foregroundStyle(YolloaColor.primaryInk)
                Spacer()
                Text(selectedKind.lastUpdated)
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.tertiaryInk)
            }

            Text(selectedKind.subtitle)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var sectionsStack: some View {
        VStack(spacing: YolloaSpacing.sm) {
            ForEach(selectedKind.sections) { section in
                VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                    HStack(spacing: YolloaSpacing.xs) {
                        Text(section.heading)
                            .font(YolloaTypography.cardTitle)
                            .foregroundStyle(YolloaColor.primaryInk)

                        Spacer(minLength: YolloaSpacing.xs)

                        if let badge = section.badgeText, !badge.isEmpty {
                            Text(badge)
                                .font(YolloaTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(YolloaColor.periwinkleAccent)
                                .padding(.horizontal, YolloaSpacing.xs)
                                .padding(.vertical, 3)
                                .background(YolloaColor.lavenderSurface, in: Capsule())
                        }
                    }

                    Text(section.body)
                        .font(YolloaTypography.cardSubtitle)
                        .foregroundStyle(YolloaColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(YolloaSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .yolloaCardStyle()
                .accessibilityElement(children: .combine)
            }
        }
    }

    var copySummaryButton: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
            YolloaSecondaryButton(
                title: "Copy \(selectedKind.title) Summary",
                leadingSystemImage: "doc.on.doc"
            ) {
                copyCurrentDocumentSummary()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let copiedMessage {
                SettingsFeedbackBanner(text: copiedMessage, isError: false)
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
