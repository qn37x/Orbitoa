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
                VStack(alignment: .leading, spacing: TiimoSpacing.lg) {
                    detailsCard
                    colorSwatchCard
                    visibilityCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    TiimoPrimaryButton(
                        title: "Add Calendar",
                        trailingSystemImage: "plus",
                        isEnabled: canSubmit
                    ) {
                        if onAdd(draft) {
                            dismiss()
                        }
                    }
                }
                .padding(TiimoSpacing.md)
            }
            .background(TiimoColor.canvas)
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
        VStack(alignment: .leading, spacing: TiimoSpacing.md) {
            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                Text("Calendar title")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)

                TextField("e.g. Studio Schedule", text: $draft.title)
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .padding(.horizontal, TiimoSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        TiimoColor.canvas,
                        in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                            .strokeBorder(TiimoColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Calendar title")
            }

            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                Text("Provider")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)

                Picker("Provider", selection: $draft.provider) {
                    ForEach(CalendarProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Calendar provider")
            }

            VStack(alignment: .leading, spacing: TiimoSpacing.xs) {
                Text("Account email (optional)")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)

                TextField("alex@domain.com", text: $draft.accountEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .textContentType(.emailAddress)
                    .font(TiimoTypography.cardSubtitle)
                    .foregroundStyle(TiimoColor.primaryInk)
                    .padding(.horizontal, TiimoSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        TiimoColor.canvas,
                        in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
                            .strokeBorder(TiimoColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Account email")
            }
        }
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private var colorSwatchCard: some View {
        VStack(alignment: .leading, spacing: TiimoSpacing.sm) {
            Text("FEED COLOR")
                .font(TiimoTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(TiimoColor.secondaryInk)

            HStack(spacing: TiimoSpacing.sm) {
                ForEach(colorSwatches, id: \.hex) { swatch in
                    let isSelected = CalendarSyncEngine.normalizeColorHex(draft.colorHex) == swatch.hex
                    Button {
                        draft.colorHex = swatch.hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(TiimoColor.hex(swatch.hex))
                                .frame(width: 34, height: 34)

                            if isSelected {
                                Circle()
                                    .strokeBorder(TiimoColor.primaryInk, lineWidth: 2.5)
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
        .padding(TiimoSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .tiimoCardStyle()
    }

    private var visibilityCard: some View {
        Toggle(isOn: $draft.isVisibleInTimeline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show on Today timeline")
                    .font(TiimoTypography.cardTitle)
                    .foregroundStyle(TiimoColor.primaryInk)

                Text("Overlay events alongside your planned tasks")
                    .font(TiimoTypography.caption)
                    .foregroundStyle(TiimoColor.secondaryInk)
            }
        }
        .tint(TiimoColor.periwinkleAccent)
        .padding(TiimoSpacing.md)
        .tiimoCardStyle()
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: TiimoSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(TiimoColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(TiimoTypography.caption)
                .foregroundStyle(TiimoColor.destructive)
        }
        .padding(TiimoSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            TiimoColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: TiimoRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
