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
                VStack(alignment: .leading, spacing: YolloaSpacing.lg) {
                    detailsCard
                    colorSwatchCard
                    visibilityCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    YolloaPrimaryButton(
                        title: "Add Calendar",
                        trailingSystemImage: "plus",
                        isEnabled: canSubmit
                    ) {
                        if onAdd(draft) {
                            dismiss()
                        }
                    }
                }
                .padding(YolloaSpacing.md)
            }
            .background(YolloaColor.canvas)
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
        VStack(alignment: .leading, spacing: YolloaSpacing.md) {
            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("Calendar title")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)

                TextField("e.g. Studio Schedule", text: $draft.title)
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .padding(.horizontal, YolloaSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        YolloaColor.canvas,
                        in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                            .strokeBorder(YolloaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Calendar title")
            }

            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("Provider")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)

                Picker("Provider", selection: $draft.provider) {
                    ForEach(CalendarProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Calendar provider")
            }

            VStack(alignment: .leading, spacing: YolloaSpacing.xs) {
                Text("Account email (optional)")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)

                TextField("alex@domain.com", text: $draft.accountEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .textContentType(.emailAddress)
                    .font(YolloaTypography.cardSubtitle)
                    .foregroundStyle(YolloaColor.primaryInk)
                    .padding(.horizontal, YolloaSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        YolloaColor.canvas,
                        in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
                            .strokeBorder(YolloaColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Account email")
            }
        }
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private var colorSwatchCard: some View {
        VStack(alignment: .leading, spacing: YolloaSpacing.sm) {
            Text("FEED COLOR")
                .font(YolloaTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(YolloaColor.secondaryInk)

            HStack(spacing: YolloaSpacing.sm) {
                ForEach(colorSwatches, id: \.hex) { swatch in
                    let isSelected = CalendarSyncEngine.normalizeColorHex(draft.colorHex) == swatch.hex
                    Button {
                        draft.colorHex = swatch.hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(YolloaColor.hex(swatch.hex))
                                .frame(width: 34, height: 34)

                            if isSelected {
                                Circle()
                                    .strokeBorder(YolloaColor.primaryInk, lineWidth: 2.5)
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
        .padding(YolloaSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .yolloaCardStyle()
    }

    private var visibilityCard: some View {
        Toggle(isOn: $draft.isVisibleInTimeline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show on Today timeline")
                    .font(YolloaTypography.cardTitle)
                    .foregroundStyle(YolloaColor.primaryInk)

                Text("Overlay events alongside your planned tasks")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
        .tint(YolloaColor.periwinkleAccent)
        .padding(YolloaSpacing.md)
        .yolloaCardStyle()
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: YolloaSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(YolloaColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(YolloaTypography.caption)
                .foregroundStyle(YolloaColor.destructive)
        }
        .padding(YolloaSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            YolloaColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: YolloaRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
