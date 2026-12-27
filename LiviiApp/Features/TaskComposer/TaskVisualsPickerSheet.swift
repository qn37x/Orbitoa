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
    let badgeColor: LiviiBadgeColor
}

/// Full-screen OLED "Choose visuals" sheet opened by tapping the circular badge in "Add task".
struct TaskVisualsPickerSheet: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.dismiss) private var dismiss

    @Binding var selectedEmoji: String
    @Binding var selectedBadgeColor: LiviiBadgeColor
    @Binding var hasCustomVisual: Bool

    @State private var draftEmoji: String
    @State private var draftBadgeColor: LiviiBadgeColor
    @State private var draftHasVisual: Bool
    @State private var customColor: Color
    @State private var activeTab: TaskVisualPickerTab = .color
    @State private var customEmojiInput = ""

    private static let swatches: [VisualColorSwatch] = [
        VisualColorSwatch(id: "lav-1", color: LiviiColor.hex("#B89DF8"), badgeColor: .lavender),
        VisualColorSwatch(id: "lav-2", color: LiviiColor.hex("#D5C4FA"), badgeColor: .lavender),
        VisualColorSwatch(id: "lav-3", color: LiviiColor.hex("#EFE9FE"), badgeColor: .lavender),
        VisualColorSwatch(id: "sky-1", color: LiviiColor.hex("#C9D5FF"), badgeColor: .sky),
        VisualColorSwatch(id: "sky-2", color: LiviiColor.hex("#DEE6FF"), badgeColor: .sky),
        VisualColorSwatch(id: "sky-3", color: LiviiColor.hex("#F1F4FF"), badgeColor: .sky),
        VisualColorSwatch(id: "mint-1", color: LiviiColor.hex("#77D4B0"), badgeColor: .mint),
        VisualColorSwatch(id: "mint-2", color: LiviiColor.hex("#B3E8D3"), badgeColor: .mint),
        VisualColorSwatch(id: "mint-3", color: LiviiColor.hex("#DDF5EC"), badgeColor: .mint),
        VisualColorSwatch(id: "sage-1", color: LiviiColor.hex("#9CB49C"), badgeColor: .sage),
        VisualColorSwatch(id: "sage-2", color: LiviiColor.hex("#C5D4C5"), badgeColor: .sage),
        VisualColorSwatch(id: "sage-3", color: LiviiColor.hex("#E6ECE6"), badgeColor: .sage),
        VisualColorSwatch(id: "blush-1", color: LiviiColor.hex("#FFBFE5"), badgeColor: .blush),
        VisualColorSwatch(id: "blush-2", color: LiviiColor.hex("#FFDCF0"), badgeColor: .blush),
        VisualColorSwatch(id: "blush-3", color: LiviiColor.hex("#FFEDF7"), badgeColor: .blush),
        VisualColorSwatch(id: "peach-1", color: LiviiColor.hex("#FF9E6B"), badgeColor: .peach),
        VisualColorSwatch(id: "peach-2", color: LiviiColor.hex("#FFC7A8"), badgeColor: .peach),
        VisualColorSwatch(id: "peach-3", color: LiviiColor.hex("#FFE4D4"), badgeColor: .peach),
        VisualColorSwatch(id: "cream-1", color: LiviiColor.hex("#F5E7CE"), badgeColor: .cream),
        VisualColorSwatch(id: "cream-2", color: LiviiColor.hex("#F9EFE0"), badgeColor: .cream),
        VisualColorSwatch(id: "cream-3", color: LiviiColor.hex("#FCF7EF"), badgeColor: .cream),
        VisualColorSwatch(id: "butter-1", color: LiviiColor.hex("#FFF099"), badgeColor: .butter),
        VisualColorSwatch(id: "butter-2", color: LiviiColor.hex("#E4E6B8"), badgeColor: .butter)
    ]

    private static let emojiCatalog: [String] = [
        "🎯", "💻", "🧹", "📚", "💪", "🛒",
        "📧", "🎨", "📞", "🧘", "🍳", "🚀",
        "🪴", "🐾", "✈️", "💡", "📝", "🎵",
        "⏰", "💧", "🔔", "🍞", "🗑️", "❤️"
    ]

    init(
        selectedEmoji: Binding<String>,
        selectedBadgeColor: Binding<LiviiBadgeColor>,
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
        VStack(spacing: LiviiSpacing.lg) {
            topBar

            previewHero

            tabStrip

            ScrollView(showsIndicators: false) {
                tabContent
                    .padding(.bottom, LiviiSpacing.xl)
            }
        }
        .padding(.horizontal, LiviiSpacing.md)
        .padding(.top, LiviiSpacing.md)
        .background(LiviiColor.canvas.ignoresSafeArea())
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
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Cancel")

            Spacer()

            Text("Choose visuals")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(LiviiColor.primaryInk)

            Spacer()

            Button {
                selectedEmoji = draftEmoji
                selectedBadgeColor = draftBadgeColor
                hasCustomVisual = draftHasVisual
                dismiss()
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Circle())
                    .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Apply visuals")
        }
    }

    var previewHero: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LiviiColor.oledSurface.opacity(0.45))
                .frame(height: 176)

            Circle()
                .fill(draftHasVisual ? customColor : LiviiColor.oledElevated)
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
        HStack(spacing: LiviiSpacing.xs) {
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
                    .foregroundStyle(LiviiColor.primaryInk)
            }

            tabPill(.photo) {
                Image(systemName: "photo")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(LiviiColor.primaryInk)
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
                .background(LiviiColor.oledSurface, in: Capsule())
                .overlay(
                    Capsule()
                        .strokeBorder(
                            isSelected ? LiviiColor.primaryInk : LiviiColor.hairlineBorder,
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
                        .fill(LiviiColor.canvas)
                        .frame(width: 58, height: 58)
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    !draftHasVisual ? LiviiColor.primaryInk : LiviiColor.hairlineBorder,
                                    lineWidth: !draftHasVisual ? 2 : 1.5
                                )
                        )
                    Rectangle()
                        .fill(LiviiColor.primaryInk.opacity(0.85))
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
                                        ? LiviiColor.primaryInk : Color.clear,
                                    lineWidth: 2.5
                                )
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(swatch.badgeColor.displayName)
            }
        }
        .padding(.top, LiviiSpacing.xs)
    }

    var emojiGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 6)
        return VStack(spacing: LiviiSpacing.md) {
            TextField("Type any emoji…", text: $customEmojiInput)
                .font(.system(size: 16))
                .foregroundStyle(LiviiColor.primaryInk)
                .padding(.horizontal, LiviiSpacing.md)
                .frame(height: 46)
                .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
                                draftEmoji == emoji ? LiviiColor.warmCream.opacity(0.22) : LiviiColor.oledSurface,
                                in: Circle()
                            )
                            .overlay(
                                Circle()
                                    .strokeBorder(
                                        draftEmoji == emoji ? LiviiColor.warmCream : Color.clear,
                                        lineWidth: 1.5
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.top, LiviiSpacing.xs)
    }

    var mediaPlaceholder: some View {
        VStack(spacing: LiviiSpacing.sm) {
            Image(systemName: activeTab == .camera ? "camera.fill" : "photo.on.rectangle")
                .font(.system(size: 28))
                .foregroundStyle(LiviiColor.warmCream)
            Text(activeTab == .camera ? "Camera icons" : "Photo icons")
                .font(LiviiTypography.cardTitle)
                .foregroundStyle(LiviiColor.primaryInk)
            Text("Pick a pastel color or emoji above to style this task badge.")
                .font(LiviiTypography.cardSubtitle)
                .foregroundStyle(LiviiColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(LiviiSpacing.xl)
        .background(LiviiColor.oledSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
