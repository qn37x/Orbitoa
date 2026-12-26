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
    let badgeColor: NebliiBadgeColor
}

/// Full-screen OLED "Choose visuals" sheet opened by tapping the circular badge in "Add task".
struct TaskVisualsPickerSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedEmoji: String
    @Binding var selectedBadgeColor: NebliiBadgeColor
    @Binding var hasCustomVisual: Bool

    @State private var draftEmoji: String
    @State private var draftBadgeColor: NebliiBadgeColor
    @State private var draftHasVisual: Bool
    @State private var customColor: Color
    @State private var activeTab: TaskVisualPickerTab = .color
    @State private var customEmojiInput = ""

    private static let swatches: [VisualColorSwatch] = [
        VisualColorSwatch(id: "lav-1", color: NebliiColor.hex("#B89DF8"), badgeColor: .lavender),
        VisualColorSwatch(id: "lav-2", color: NebliiColor.hex("#D5C4FA"), badgeColor: .lavender),
        VisualColorSwatch(id: "lav-3", color: NebliiColor.hex("#EFE9FE"), badgeColor: .lavender),
        VisualColorSwatch(id: "sky-1", color: NebliiColor.hex("#C9D5FF"), badgeColor: .sky),
        VisualColorSwatch(id: "sky-2", color: NebliiColor.hex("#DEE6FF"), badgeColor: .sky),
        VisualColorSwatch(id: "sky-3", color: NebliiColor.hex("#F1F4FF"), badgeColor: .sky),
        VisualColorSwatch(id: "mint-1", color: NebliiColor.hex("#77D4B0"), badgeColor: .mint),
        VisualColorSwatch(id: "mint-2", color: NebliiColor.hex("#B3E8D3"), badgeColor: .mint),
        VisualColorSwatch(id: "mint-3", color: NebliiColor.hex("#DDF5EC"), badgeColor: .mint),
        VisualColorSwatch(id: "sage-1", color: NebliiColor.hex("#9CB49C"), badgeColor: .sage),
        VisualColorSwatch(id: "sage-2", color: NebliiColor.hex("#C5D4C5"), badgeColor: .sage),
        VisualColorSwatch(id: "sage-3", color: NebliiColor.hex("#E6ECE6"), badgeColor: .sage),
        VisualColorSwatch(id: "blush-1", color: NebliiColor.hex("#FFBFE5"), badgeColor: .blush),
        VisualColorSwatch(id: "blush-2", color: NebliiColor.hex("#FFDCF0"), badgeColor: .blush),
        VisualColorSwatch(id: "blush-3", color: NebliiColor.hex("#FFEDF7"), badgeColor: .blush),
        VisualColorSwatch(id: "peach-1", color: NebliiColor.hex("#FF9E6B"), badgeColor: .peach),
        VisualColorSwatch(id: "peach-2", color: NebliiColor.hex("#FFC7A8"), badgeColor: .peach),
        VisualColorSwatch(id: "peach-3", color: NebliiColor.hex("#FFE4D4"), badgeColor: .peach),
        VisualColorSwatch(id: "cream-1", color: NebliiColor.hex("#F5E7CE"), badgeColor: .cream),
        VisualColorSwatch(id: "cream-2", color: NebliiColor.hex("#F9EFE0"), badgeColor: .cream),
        VisualColorSwatch(id: "cream-3", color: NebliiColor.hex("#FCF7EF"), badgeColor: .cream),
        VisualColorSwatch(id: "butter-1", color: NebliiColor.hex("#FFF099"), badgeColor: .butter),
        VisualColorSwatch(id: "butter-2", color: NebliiColor.hex("#E4E6B8"), badgeColor: .butter)
    ]

    private static let emojiCatalog: [String] = [
        "🎯", "💻", "🧹", "📚", "💪", "🛒",
        "📧", "🎨", "📞", "🧘", "🍳", "🚀",
        "🪴", "🐾", "✈️", "💡", "📝", "🎵",
        "⏰", "💧", "🔔", "🍞", "🗑️", "❤️"
    ]

    init(
        selectedEmoji: Binding<String>,
        selectedBadgeColor: Binding<NebliiBadgeColor>,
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
        VStack(spacing: NebliiSpacing.lg) {
            topBar

            previewHero

            tabStrip

            ScrollView(showsIndicators: false) {
                tabContent
                    .padding(.bottom, NebliiSpacing.xl)
            }
        }
        .padding(.horizontal, NebliiSpacing.md)
        .padding(.top, NebliiSpacing.md)
        .background(NebliiColor.canvas.ignoresSafeArea())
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
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")

            Spacer()

            Text("Choose visuals")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(NebliiColor.primaryInk)

            Spacer()

            Button {
                selectedEmoji = draftEmoji
                selectedBadgeColor = draftBadgeColor
                hasCustomVisual = draftHasVisual
                dismiss()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(NebliiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(reduceTransparency ? NebliiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Apply visuals")
        }
    }

    var previewHero: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(NebliiColor.oledSurface.opacity(0.45))
                .frame(height: 176)

            Circle()
                .fill(draftHasVisual ? customColor : NebliiColor.oledElevated)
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
        HStack(spacing: NebliiSpacing.xs) {
            tabPill(.color) {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: [.red, .yellow, .green, .cyan, .blue, .pink, .red],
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
                    .foregroundStyle(NebliiColor.primaryInk)
            }

            tabPill(.photo) {
                Image(systemName: "photo")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(NebliiColor.primaryInk)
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
                .background(NebliiColor.oledSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? NebliiColor.primaryInk : NebliiColor.hairlineBorder,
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
                            colors: [.red, .yellow, .green, .cyan, .blue, .pink, .red],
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
                        .fill(NebliiColor.canvas)
                        .frame(width: 58, height: 58)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    !draftHasVisual ? NebliiColor.primaryInk : NebliiColor.hairlineBorder,
                                    lineWidth: !draftHasVisual ? 2 : 1.5
                                )
                        )
                    Rectangle()
                        .fill(NebliiColor.primaryInk.opacity(0.85))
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
                                        ? NebliiColor.primaryInk : Color.clear,
                                    lineWidth: 2.5
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(swatch.badgeColor.displayName)
            }
        }
        .padding(.top, NebliiSpacing.xs)
    }

    var emojiGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 6)
        return VStack(spacing: NebliiSpacing.md) {
            TextField("Type any emoji…", text: $customEmojiInput)
                .font(.system(size: 16))
                .foregroundStyle(NebliiColor.primaryInk)
                .padding(.horizontal, NebliiSpacing.md)
                .frame(height: 46)
                .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                                draftEmoji == emoji ? NebliiColor.warmCream.opacity(0.22) : NebliiColor.oledSurface,
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        draftEmoji == emoji ? NebliiColor.warmCream : Color.clear,
                                        lineWidth: 1.5
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, NebliiSpacing.xs)
    }

    var mediaPlaceholder: some View {
        VStack(spacing: NebliiSpacing.sm) {
            Image(systemName: activeTab == .camera ? "camera.fill" : "photo.on.rectangle")
                .font(.system(size: 28))
                .foregroundStyle(NebliiColor.warmCream)
            Text(activeTab == .camera ? "Camera icons" : "Photo icons")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)
            Text("Pick a pastel color or emoji above to style this task badge.")
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(NebliiSpacing.xl)
        .background(NebliiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
