import SwiftUI

/// Sheet allowing the user to configure and add an external calendar feed manually.
public struct AddCalendarSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: CustomCalendarDraft

    public let errorMessage: String?
    public let onAdd: (CustomCalendarDraft) -> Bool

    private let colorSwatches: [(name: String, hex: String)] = [
        ("Periwinkle", "#8B78FF"),
        ("Mint", "#47C983"),
        ("Sky", "#5B8CFF"),
        ("Peach", "#FFB36B"),
        ("Blush", "#E57399"),
        ("Teal", "#3AA89A")
    ]

    public init(
        initialDraft: CustomCalendarDraft = CustomCalendarDraft(),
        errorMessage: String? = nil,
        onAdd: @escaping (CustomCalendarDraft) -> Bool
    ) {
        _draft = State(initialValue: initialDraft)
        self.errorMessage = errorMessage
        self.onAdd = onAdd
    }

    private var canSubmit: Bool {
        !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: OrbitoaSpacing.lg) {
                    detailsCard
                    colorSwatchCard
                    visibilityCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    OrbitoaPrimaryButton(
                        title: "Add Calendar",
                        trailingSystemImage: "plus",
                        isEnabled: canSubmit
                    ) {
                        if onAdd(draft) {
                            dismiss()
                        }
                    }
                }
                .padding(OrbitoaSpacing.md)
            }
            .background(OrbitoaColor.canvas)
            .navigationTitle("Add Calendar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.md) {
            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("Calendar title")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                TextField("e.g. Studio Schedule", text: $draft.title)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        OrbitoaColor.canvas,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Calendar title")
            }

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("Provider")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                Picker("Provider", selection: $draft.provider) {
                    ForEach(CalendarProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Calendar provider")
            }

            VStack(alignment: .leading, spacing: OrbitoaSpacing.xs) {
                Text("Account email (optional)")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)

                TextField("alex@domain.com", text: $draft.accountEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .textContentType(.emailAddress)
                    .font(OrbitoaTypography.cardSubtitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        OrbitoaColor.canvas,
                        in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
                            .strokeBorder(OrbitoaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Account email")
            }
        }
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private var colorSwatchCard: some View {
        VStack(alignment: .leading, spacing: OrbitoaSpacing.sm) {
            Text("FEED COLOR")
                .font(OrbitoaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(OrbitoaColor.secondaryInk)

            HStack(spacing: OrbitoaSpacing.sm) {
                ForEach(colorSwatches, id: \.hex) { swatch in
                    let isSelected = CalendarSyncEngine.normalizeColorHex(draft.colorHex) == swatch.hex
                    Button {
                        draft.colorHex = swatch.hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(OrbitoaColor.hex(swatch.hex))
                                .frame(width: 34, height: 34)

                            if isSelected {
                                Circle()
                                    .strokeBorder(OrbitoaColor.primaryInk, lineWidth: 2.5)
                                    .frame(width: 42, height: 42)
                            }
                        }
                        .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(swatch.name) color")
                    .accessibilityValue(isSelected ? "Selected" : "Not selected")
                }
            }
        }
        .padding(OrbitoaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .orbitoaCardStyle()
    }

    private var visibilityCard: some View {
        Toggle(isOn: $draft.isVisibleInTimeline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show on Today timeline")
                    .font(OrbitoaTypography.cardTitle)
                    .foregroundStyle(OrbitoaColor.primaryInk)

                Text("Overlay events alongside your planned tasks")
                    .font(OrbitoaTypography.caption)
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
        .tint(OrbitoaColor.periwinkleAccent)
        .padding(OrbitoaSpacing.md)
        .orbitoaCardStyle()
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(OrbitoaColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(OrbitoaTypography.caption)
                .foregroundStyle(OrbitoaColor.destructive)
        }
        .padding(OrbitoaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            OrbitoaColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: OrbitoaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
