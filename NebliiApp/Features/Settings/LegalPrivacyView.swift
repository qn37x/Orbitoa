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
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                localFirstHeroCard
                documentPills
                documentHeader
                sectionsStack
                copySummaryButton
            }
            .padding(NebliiSpacing.md)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .navigationTitle("Privacy & Legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private extension LegalPrivacyView {
    var localFirstHeroCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack(spacing: NebliiSpacing.sm) {
                NebliiIconBadge(
                    icon: "lock.shield.fill",
                    isSystemImage: true,
                    color: .mint,
                    size: 44
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Local-First by Design")
                        .font(NebliiTypography.editorialHeadline)
                        .foregroundStyle(NebliiColor.primaryInk)

                    Text("Your plans stay on your device — never sold or tracked.")
                        .font(NebliiTypography.caption)
                        .foregroundStyle(NebliiColor.secondaryInk)
                }
            }

            HStack(spacing: NebliiSpacing.xs) {
                highlightPill(title: "On-Device SwiftData", systemImage: "internaldrive")
                highlightPill(title: "Zero Ad Trackers", systemImage: "eye.slash")
            }
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            reduceTransparency ? NebliiColor.elevatedSurface : NebliiColor.lavenderSurface,
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
                .strokeBorder(NebliiColor.divider, lineWidth: reduceTransparency ? 1 : 0)
        )
    }

    func highlightPill(title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(NebliiTypography.caption)
            .fontWeight(.semibold)
            .foregroundStyle(NebliiColor.primaryInk)
            .padding(.horizontal, NebliiSpacing.sm)
            .padding(.vertical, 6)
            .background(NebliiColor.elevatedSurface, in: Capsule())
    }

    var documentPills: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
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
                                .font(NebliiTypography.caption)
                                .fontWeight(isSelected ? .bold : .medium)
                        }
                        .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                        .padding(.horizontal, NebliiSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule().fill(
                                isSelected ? NebliiColor.periwinkleAccent : NebliiColor.elevatedSurface
                            )
                        )
                        .overlay(
                            Capsule().strokeBorder(
                                isSelected ? Color.clear : NebliiColor.divider,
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
        VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
            HStack {
                Text(selectedKind.title)
                    .font(NebliiTypography.editorialHeadline)
                    .foregroundStyle(NebliiColor.primaryInk)
                Spacer()
                Text(selectedKind.lastUpdated)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.tertiaryInk)
            }

            Text(selectedKind.subtitle)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    var sectionsStack: some View {
        VStack(spacing: NebliiSpacing.sm) {
            ForEach(selectedKind.sections) { section in
                VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                    HStack(spacing: NebliiSpacing.xs) {
                        Text(section.heading)
                            .font(NebliiTypography.cardTitle)
                            .foregroundStyle(NebliiColor.primaryInk)

                        Spacer(minLength: NebliiSpacing.xs)

                        if let badge = section.badgeText, !badge.isEmpty {
                            Text(badge)
                                .font(NebliiTypography.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(NebliiColor.periwinkleAccent)
                                .padding(.horizontal, NebliiSpacing.xs)
                                .padding(.vertical, 3)
                                .background(NebliiColor.lavenderSurface, in: Capsule())
                        }
                    }

                    Text(section.body)
                        .font(NebliiTypography.cardSubtitle)
                        .foregroundStyle(NebliiColor.secondaryInk)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(NebliiSpacing.md)
                .frame(maxWidth: .infinity, alignment: .leading)
                .nebliiCardStyle()
                .accessibilityElement(children: .combine)
            }
        }
    }

    var copySummaryButton: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            NebliiSecondaryButton(
                title: "Copy \(selectedKind.title) Summary",
                leadingSystemImage: "doc.on.doc"
            ) {
                copyCurrentDocumentSummary()
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let copiedMessage {
                SettingsFeedbackBanner(text: copiedMessage, isError: false)
                    .nebliiAutoDismiss(id: copiedMessage, after: .seconds(3.5)) {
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
