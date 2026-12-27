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
            VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                localFirstHeroCard
                documentPills
                documentHeader
                sectionsStack
                copySummaryButton
            }
            .padding(LiviiSpacing.md)
        }
        .background(LiviiColor.canvas.ignoresSafeArea())
        .navigationTitle("Privacy & Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension LegalPrivacyView {
    var localFirstHeroCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            HStack(spacing: LiviiSpacing.sm) {
                LiviiIconBadge(
                    icon: "lock.shield.fill",
                    isSystemImage: true,
                    color: .mint,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Local-First by Design")
                        .font(LiviiTypography.editorialHeadline)
                        .foregroundStyle(LiviiColor.primaryInk)

                    Text("Your plans stay on your device — never sold or tracked.")
                        .font(LiviiTypography.caption)
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
            }

            HStack(spacing: LiviiSpacing.xs) {
                highlightPill(title: "On-Device SwiftData", systemImage: "internaldrive")
                highlightPill(title: "Zero Ad Trackers", systemImage: "eye.slash")
            }
        }
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? LiviiColor.elevatedSurface : LiviiColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)
                .strokeBorder(LiviiColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    func highlightPill(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(LiviiTypography.caption)
            .fontWeight(.semibold)
            .foregroundStyle(LiviiColor.primaryInk)
            .padding(.horizontal, LiviiSpacing.sm)
            .padding(.vertical, 6)
            .background(LiviiColor.elevatedSurface, in: Capsule())
    }

    var documentPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LiviiSpacing.xs) {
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
                                .font(LiviiTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? LiviiColor.invertedInk : LiviiColor.primaryInk)
                        .padding(.horizontal, LiviiSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? LiviiColor.periwinkleAccent : LiviiColor.elevatedSurface
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                isSelected ? Color.clear : LiviiColor.divider,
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
        VStack(alignment: .leading, spacing: LiviiSpacing.xxs) {
            HStack {
                Text(selectedKind.title)
                    .font(LiviiTypography.editorialHeadline)
                    .foregroundStyle(LiviiColor.primaryInk)
                Spacer()
                Text(selectedKind.lastUpdated)
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.tertiaryInk)
            }

            Text(selectedKind.subtitle)
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var sectionsStack: some View {
        VStack(spacing: LiviiSpacing.sm) {
            ForEach(selectedKind.sections) { section in
                VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                    HStack(spacing: LiviiSpacing.xs) {
                        Text(section.heading)
                            .font(LiviiTypography.cardTitle)
                            .foregroundStyle(LiviiColor.primaryInk)

                        Spacer(minLength: LiviiSpacing.xs)

                        if let badge = section.badgeText, !badge.isEmpty {
                            Text(badge)
                                .font(LiviiTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(LiviiColor.periwinkleAccent)
                                .padding(.horizontal, LiviiSpacing.xs)
                                .padding(.vertical, 3)
                                .background(LiviiColor.lavenderSurface, in: Capsule())
                        }
                    }

                    Text(section.body)
                        .font(LiviiTypography.cardSubtitle)
                        .foregroundStyle(LiviiColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(LiviiSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liviiCardStyle()
                .accessibilityElement(children: .combine)
            }
        }
    }

    var copySummaryButton: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
            LiviiSecondaryButton(
                title: "Copy \(selectedKind.title) Summary",
                leadingSystemImage: "doc.on.doc"
            ) {
                copyCurrentDocumentSummary()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let copiedMessage {
                SettingsFeedbackBanner(text: copiedMessage, isError: false)
                    .liviiAutoDismiss(id: copiedMessage, after: .seconds(3.5)) {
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
