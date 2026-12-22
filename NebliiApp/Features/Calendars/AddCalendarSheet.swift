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
                VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                    detailsCard
                    colorSwatchCard
                    visibilityCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    NebliiPrimaryButton(
                        title: "Add Calendar",
                        trailingSystemImage: "plus",
                        isEnabled: canSubmit
                    ) {
                        if onAdd(draft) {
                            dismiss()
                        }
                    }
                }
                .padding(NebliiSpacing.md)
            }
            .background(NebliiColor.canvas)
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
        VStack(alignment: .leading, spacing: NebliiSpacing.md) {
            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("Calendar title")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("e.g. Studio Schedule", text: $draft.title)
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        NebliiColor.canvas,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Calendar title")
            }

            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("Provider")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)

                Picker("Provider", selection: $draft.provider) {
                    ForEach(CalendarProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Calendar provider")
            }

            VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
                Text("Account email (optional)")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)

                TextField("alex@domain.com", text: $draft.accountEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .textContentType(.emailAddress)
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.primaryInk)
                    .padding(.horizontal, NebliiSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        NebliiColor.canvas,
                        in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
                            .strokeBorder(NebliiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Account email")
            }
        }
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private var colorSwatchCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("FEED COLOR")
                .font(NebliiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(NebliiColor.secondaryInk)

            HStack(spacing: NebliiSpacing.sm) {
                ForEach(colorSwatches, id: \.hex) { swatch in
                    let isSelected = CalendarSyncEngine.normalizeColorHex(draft.colorHex) == swatch.hex
                    Button {
                        draft.colorHex = swatch.hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(NebliiColor.hex(swatch.hex))
                                .frame(width: 34, height: 34)

                            if isSelected {
                                Circle()
                                    .strokeBorder(NebliiColor.primaryInk, lineWidth: 2.5)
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
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nebliiCardStyle()
    }

    private var visibilityCard: some View {
        Toggle(isOn: $draft.isVisibleInTimeline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show on Today timeline")
                    .font(NebliiTypography.cardTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text("Overlay events alongside your planned tasks")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }
        }
        .tint(NebliiColor.periwinkleAccent)
        .padding(NebliiSpacing.md)
        .nebliiCardStyle()
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: NebliiSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(NebliiColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.caption)
                .foregroundStyle(NebliiColor.destructive)
        }
        .padding(NebliiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            NebliiColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: NebliiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
