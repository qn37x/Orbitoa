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
            VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                localFirstHeroCard
                documentPills
                documentHeader
                sectionsStack
                copySummaryButton
            }
            .padding(TiimoSpacing.md)
        }
        .background(TiimoColor.canvas.ignoresSafeArea())
        .navigationTitle("Privacy & Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension LegalPrivacyView {
    var localFirstHeroCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            HStack(spacing: TiimoSpacing.sm) {
                TiimoIconBadge(
                    icon: "lock.shield.fill",
                    isSystemImage: true,
                    color: .mint,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Local-First by Design")
                        .font(TiimoTypography.editorialHeadline)
                        .foregroundStyle(TiimoColor.primaryInk)

                    Text("Your plans stay on your device — never sold or tracked.")
                        .font(TiimoTypography.caption)
                        .foregroundStyle(TiimoColor.secondaryInk)
                }
            }

            HStack(spacing: TiimoSpacing.xs) {
                highlightPill(title: "On-Device SwiftData", systemImage: "internaldrive")
                highlightPill(title: "Zero Ad Trackers", systemImage: "eye.slash")
            }
        }
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? TiimoColor.elevatedSurface : TiimoColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: TiimoRadius.card, style: .continuous)
                .strokeBorder(TiimoColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    func highlightPill(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(TiimoTypography.caption)
            .fontWeight(.semibold)
            .foregroundStyle(TiimoColor.primaryInk)
            .padding(.horizontal, TiimoSpacing.sm)
            .padding(.vertical, 6)
            .background(TiimoColor.elevatedSurface, in: Capsule())
    }

    var documentPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: TiimoSpacing.xs) {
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
                                .font(TiimoTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? TiimoColor.invertedInk : TiimoColor.primaryInk)
                        .padding(.horizontal, TiimoSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? TiimoColor.periwinkleAccent : TiimoColor.elevatedSurface
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                isSelected ? Color.clear : TiimoColor.divider,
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
        VStack(alignment: .leading, spacing: TiimoSpacing.xxs) {
            HStack {
                Text(selectedKind.title)
                    .font(TiimoTypography.editorialHeadline)
                    .foregroundStyle(TiimoColor.primaryInk)
                Spacer()
                Text(selectedKind.lastUpdated)
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.tertiaryInk)
            }

            Text(selectedKind.subtitle)
                .font(TiimoTypography.cardSubtitle)
                .foregroundStyle(TiimoColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var sectionsStack: some View {
        VStack(spacing: TiimoSpacing.sm) {
            ForEach(selectedKind.sections) { section in
                VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                    HStack(spacing: TiimoSpacing.xs) {
                        Text(section.heading)
                            .font(TiimoTypography.cardTitle)
                            .foregroundStyle(TiimoColor.primaryInk)

                        Spacer(minLength: TiimoSpacing.xs)

                        if let badge = section.badgeText, !badge.isEmpty {
                            Text(badge)
                                .font(TiimoTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(TiimoColor.periwinkleAccent)
                                .padding(.horizontal, TiimoSpacing.xs)
                                .padding(.vertical, 3)
                                .background(TiimoColor.lavenderSurface, in: Capsule())
                        }
                    }

                    Text(section.body)
                        .font(TiimoTypography.cardSubtitle)
                        .foregroundStyle(TiimoColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(TiimoSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .tiimoCardStyle()
                .accessibilityElement(children: .combine)
            }
        }
    }

    var copySummaryButton: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
            TiimoSecondaryButton(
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
