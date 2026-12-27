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
                VStack(alignment: .leading, spacing: LiviiSpacing.lg) {
                    detailsCard
                    colorSwatchCard
                    visibilityCard

                    if let errorMessage, !errorMessage.isEmpty {
                        errorBanner(errorMessage)
                    }

                    LiviiPrimaryButton(
                        title: "Add Calendar",
                        trailingSystemImage: "plus",
                        isEnabled: canSubmit
                    ) {
                        if onAdd(draft) {
                            dismiss()
                        }
                    }
                }
                .padding(LiviiSpacing.md)
            }
            .background(LiviiColor.canvas)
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
        VStack(alignment: .leading, spacing: LiviiSpacing.md) {
            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                Text("Calendar title")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)

                TextField("e.g. Studio Schedule", text: $draft.title)
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .padding(.horizontal, LiviiSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        LiviiColor.canvas,
                        in: RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
                            .strokeBorder(LiviiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Calendar title")
            }

            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                Text("Provider")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)

                Picker("Provider", selection: $draft.provider) {
                    ForEach(CalendarProvider.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityLabel("Calendar provider")
            }

            VStack(alignment: .leading, spacing: LiviiSpacing.xs) {
                Text("Account email (optional)")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)

                TextField("alex@domain.com", text: $draft.accountEmail)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .textContentType(.emailAddress)
                    .font(LiviiTypography.cardSubtitle)
                    .foregroundStyle(LiviiColor.primaryInk)
                    .padding(.horizontal, LiviiSpacing.md)
                    .frame(minHeight: 48)
                    .background(
                        LiviiColor.canvas,
                        in: RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
                            .strokeBorder(LiviiColor.divider, lineWidth: 1)
                    )
                    .accessibilityLabel("Account email")
            }
        }
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private var colorSwatchCard: some View {
        VStack(alignment: .leading, spacing: LiviiSpacing.sm) {
            Text("FEED COLOR")
                .font(LiviiTypography.sectionPill)
                .tracking(0.8)
                .foregroundStyle(LiviiColor.secondaryInk)

            HStack(spacing: LiviiSpacing.sm) {
                ForEach(colorSwatches, id: \.hex) { swatch in
                    let isSelected = CalendarSyncEngine.normalizeColorHex(draft.colorHex) == swatch.hex
                    Button {
                        draft.colorHex = swatch.hex
                    } label: {
                        ZStack {
                            Circle()
                                .fill(LiviiColor.hex(swatch.hex))
                                .frame(width: 34, height: 34)

                            if isSelected {
                                Circle()
                                    .strokeBorder(LiviiColor.primaryInk, lineWidth: 2.5)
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
        .padding(LiviiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liviiCardStyle()
    }

    private var visibilityCard: some View {
        Toggle(isOn: $draft.isVisibleInTimeline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Show on Today timeline")
                    .font(LiviiTypography.cardTitle)
                    .foregroundStyle(LiviiColor.primaryInk)

                Text("Overlay events alongside your planned tasks")
                    .font(LiviiTypography.caption)
                    .foregroundStyle(LiviiColor.secondaryInk)
            }
        }
        .tint(LiviiColor.periwinkleAccent)
        .padding(LiviiSpacing.md)
        .liviiCardStyle()
    }

    private func errorBanner(_ text: String) -> some View {
        HStack(spacing: LiviiSpacing.xs) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(LiviiColor.destructive)
                .accessibilityHidden(true)

            Text(text)
                .font(LiviiTypography.caption)
                .foregroundStyle(LiviiColor.destructive)
        }
        .padding(LiviiSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LiviiColor.destructive.opacity(0.12),
            in: RoundedRectangle(cornerRadius: LiviiRadius.sm, style: .continuous)
        )
        .accessibilityElement(children: .combine)
    }
}
