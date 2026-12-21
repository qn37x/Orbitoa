import SwiftUI

/// Visual customization tabs matching the 4-pill bar in the "Choose visuals" sheet.
enum TaskVisualPickerTab: Int, CaseIterable, Identifiable {
    case color
    case emoji
    case camera
    case photo

    var id: Int { rawValue }
}

private struct VisualColorSwatch: Identifiable {
    let id: String
    let color: Color
    let badgeColor: OrbitoaBadgeColor
}

/// Full-screen OLED "Choose visuals" sheet opened by tapping the circular badge in "Add task".
struct TaskVisualsPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedEmoji: String
    @Binding var selectedBadgeColor: OrbitoaBadgeColor
    @Binding var hasCustomVisual: Bool

    @State private var draftEmoji: String
    @State private var draftBadgeColor: OrbitoaBadgeColor
    @State private var draftHasVisual: Bool
    @State private var customColor: Color
    @State private var activeTab: TaskVisualPickerTab = .color
    @State private var customEmojiInput = ""

    private static let swatches: [VisualColorSwatch] = [
        VisualColorSwatch(id: "lav-1", color: OrbitoaColor.hex("#B89DF8"), badgeColor: .lavender),
        VisualColorSwatch(id: "lav-2", color: OrbitoaColor.hex("#D5C4FA"), badgeColor: .lavender),
        VisualColorSwatch(id: "lav-3", color: OrbitoaColor.hex("#EFE9FE"), badgeColor: .lavender),
        VisualColorSwatch(id: "sky-1", color: OrbitoaColor.hex("#C9D5FF"), badgeColor: .sky),
        VisualColorSwatch(id: "sky-2", color: OrbitoaColor.hex("#DEE6FF"), badgeColor: .sky),
        VisualColorSwatch(id: "sky-3", color: OrbitoaColor.hex("#F1F4FF"), badgeColor: .sky),
        VisualColorSwatch(id: "mint-1", color: OrbitoaColor.hex("#77D4B0"), badgeColor: .mint),
        VisualColorSwatch(id: "mint-2", color: OrbitoaColor.hex("#B3E8D3"), badgeColor: .mint),
        VisualColorSwatch(id: "mint-3", color: OrbitoaColor.hex("#DDF5EC"), badgeColor: .mint),
        VisualColorSwatch(id: "sage-1", color: OrbitoaColor.hex("#9CB49C"), badgeColor: .sage),
        VisualColorSwatch(id: "sage-2", color: OrbitoaColor.hex("#C5D4C5"), badgeColor: .sage),
        VisualColorSwatch(id: "sage-3", color: OrbitoaColor.hex("#E6ECE6"), badgeColor: .sage),
        VisualColorSwatch(id: "blush-1", color: OrbitoaColor.hex("#FFBFE5"), badgeColor: .blush),
        VisualColorSwatch(id: "blush-2", color: OrbitoaColor.hex("#FFDCF0"), badgeColor: .blush),
        VisualColorSwatch(id: "blush-3", color: OrbitoaColor.hex("#FFEDF7"), badgeColor: .blush),
        VisualColorSwatch(id: "peach-1", color: OrbitoaColor.hex("#FF9E6B"), badgeColor: .peach),
        VisualColorSwatch(id: "peach-2", color: OrbitoaColor.hex("#FFC7A8"), badgeColor: .peach),
        VisualColorSwatch(id: "peach-3", color: OrbitoaColor.hex("#FFE4D4"), badgeColor: .peach),
        VisualColorSwatch(id: "cream-1", color: OrbitoaColor.hex("#F5E7CE"), badgeColor: .cream),
        VisualColorSwatch(id: "cream-2", color: OrbitoaColor.hex("#F9EFE0"), badgeColor: .cream),
        VisualColorSwatch(id: "cream-3", color: OrbitoaColor.hex("#FCF7EF"), badgeColor: .cream),
        VisualColorSwatch(id: "butter-1", color: OrbitoaColor.hex("#FFF099"), badgeColor: .butter),
        VisualColorSwatch(id: "butter-2", color: OrbitoaColor.hex("#E4E6B8"), badgeColor: .butter)
    ]

    private static let emojiCatalog: [String] = [
        "🎯", "💻", "🧹", "📚", "💪", "🛒",
        "📧", "🎨", "📞", "🧘", "🍳", "🚀",
        "🪴", "🐾", "✈️", "💡", "📝", "🎵",
        "⏰", "💧", "🔔", "🍞", "🗑️", "❤️"
    ]

    init(
        selectedEmoji: Binding<String>,
        selectedBadgeColor: Binding<OrbitoaBadgeColor>,
        hasCustomVisual: Binding<Bool>
    ) {
        _selectedEmoji = selectedEmoji
        _selectedBadgeColor = selectedBadgeColor
        _hasCustomVisual = hasCustomVisual
        _draftEmoji = State(initialValue: selectedEmoji.wrappedValue)
        _draftBadgeColor = State(initialValue: selectedBadgeColor.wrappedValue)
        _draftHasVisual = State(initialValue: hasCustomVisual.wrappedValue)
        _customColor = State(initialValue: selectedBadgeColor.wrappedValue.fillColor)
    }

    var body: some View {
        VStack(spacing: OrbitoaSpacing.lg) {
            topBar

            previewHero

            tabStrip

            ScrollView(showsIndicators: false) {
                tabContent
                    .padding(.bottom, OrbitoaSpacing.xl)
            }
        }
        .padding(.horizontal, OrbitoaSpacing.md)
        .padding(.top, OrbitoaSpacing.md)
        .background(OrbitoaColor.canvas.ignoresSafeArea())
    }
}

private extension TaskVisualsPickerSheet {
    var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")

            Spacer()

            Text("Choose visuals")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(OrbitoaColor.primaryInk)

            Spacer()

            Button {
                selectedEmoji = draftEmoji
                selectedBadgeColor = draftBadgeColor
                hasCustomVisual = draftHasVisual
                dismiss()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .orbitoaGlassCircle(isInteractive: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Apply visuals")
        }
    }

    var previewHero: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(OrbitoaColor.oledSurface.opacity(0.45))
                .frame(height: 176)

            Circle()
                .fill(draftHasVisual ? customColor : OrbitoaColor.oledElevated)
                .frame(width: 132, height: 132)
                .overlay {
                    if draftHasVisual && !draftEmoji.isEmpty {
                        Text(draftEmoji)
                            .font(.system(size: 56))
                    }
                }
        }
    }

    var tabStrip: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            tabPill(.color) {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                            center: .center
                        )
                    )
                    .frame(width: 20, height: 20)
            }

            tabPill(.emoji) {
                Text("😀")
                    .font(.system(size: 18))
            }

            tabPill(.camera) {
                Image(systemName: "camera")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }

            tabPill(.photo) {
                Image(systemName: "photo")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(OrbitoaColor.primaryInk)
            }
        }
    }

    func tabPill<Label: View>(
        _ tab: TaskVisualPickerTab,
        @ViewBuilder label: () -> Label
    ) -> some View {
        let isSelected = activeTab == tab
        return Button {
            activeTab = tab
        } label: {
            label()
                .frame(maxWidth: .infinity)
                .frame(height: 40)
                .background(OrbitoaColor.oledSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? OrbitoaColor.primaryInk : OrbitoaColor.hairlineBorder,
                            lineWidth: isSelected ? 1.5 : 1
                        )
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    var tabContent: some View {
        switch activeTab {
        case .color:
            colorGrid
        case .emoji:
            emojiGrid
        case .camera, .photo:
            mediaPlaceholder
        }
    }

    var colorGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 5)
        return LazyVGrid(columns: columns, spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red],
                            center: .center
                        )
                    )
                    .frame(width: 58, height: 58)

                ColorPicker("", selection: $customColor, supportsOpacity: false)
                    .labelsHidden()
                    .scaleEffect(1.6)
                    .opacity(0.02)
                    .onChange(of: customColor) { _, _ in
                        draftHasVisual = true
                    }
            }
            .accessibilityLabel("Custom color picker")

            Button {
                draftHasVisual = false
                draftEmoji = ""
            } label: {
                ZStack {
                    Circle()
                        .fill(OrbitoaColor.canvas)
                        .frame(width: 58, height: 58)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    !draftHasVisual ? OrbitoaColor.primaryInk : OrbitoaColor.hairlineBorder,
                                    lineWidth: !draftHasVisual ? 2 : 1.5
                                )
                        )
                    Rectangle()
                        .fill(OrbitoaColor.primaryInk.opacity(0.85))
                        .frame(width: 52, height: 1.5)
                        .rotationEffect(.degrees(45))
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("No color")

            ForEach(Self.swatches) { swatch in
                Button {
                    draftHasVisual = true
                    draftBadgeColor = swatch.badgeColor
                    customColor = swatch.color
                } label: {
                    Circle()
                        .fill(swatch.color)
                        .frame(width: 58, height: 58)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    draftHasVisual && customColor == swatch.color
                                        ? OrbitoaColor.primaryInk : Color.clear,
                                    lineWidth: 2.5
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(swatch.badgeColor.displayName)
            }
        }
        .padding(.top, OrbitoaSpacing.xs)
    }

    var emojiGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 6)
        return VStack(spacing: OrbitoaSpacing.md) {
            TextField("Type any emoji…", text: $customEmojiInput)
                .font(.system(size: 16))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .padding(.horizontal, OrbitoaSpacing.md)
                .frame(height: 46)
                .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .onChange(of: customEmojiInput) { _, newValue in
                    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let first = trimmed.first {
                        draftEmoji = String(first)
                        draftHasVisual = true
                    }
                }

            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(Self.emojiCatalog, id: \.self) { emoji in
                    Button {
                        draftEmoji = emoji
                        draftHasVisual = true
                    } label: {
                        Text(emoji)
                            .font(.system(size: 28))
                            .frame(width: 48, height: 48)
                            .background(
                                draftEmoji == emoji ? OrbitoaColor.warmCream.opacity(0.22) : OrbitoaColor.oledSurface,
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        draftEmoji == emoji ? OrbitoaColor.warmCream : Color.clear,
                                        lineWidth: 1.5
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, OrbitoaSpacing.xs)
    }

    var mediaPlaceholder: some View {
        VStack(spacing: OrbitoaSpacing.sm) {
            Image(systemName: activeTab == .camera ? "camera.fill" : "photo.on.rectangle")
                .font(.system(size: 28))
                .foregroundStyle(OrbitoaColor.warmCream)
            Text(activeTab == .camera ? "Camera icons" : "Photo icons")
                .font(OrbitoaTypography.cardTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
            Text("Pick a pastel color or emoji above to style this task badge.")
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(OrbitoaSpacing.xl)
        .background(OrbitoaColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
