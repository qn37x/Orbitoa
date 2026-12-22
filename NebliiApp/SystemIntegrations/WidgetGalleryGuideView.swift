import SwiftUI

/// Supported widget and Live Activity preview styles showcased in the Add a Widget guide.
public enum WidgetPreviewFamily: String, CaseIterable, Identifiable, Sendable {
    case smallToday
    case mediumTimeline
    case lockScreen
    case liveActivity

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .smallToday:
            return "Small"
        case .mediumTimeline:
            return "Medium"
        case .lockScreen:
            return "Lock Screen"
        case .liveActivity:
            return "Live Activity"
        }
    }

    public var subtitle: String {
        switch self {
        case .smallToday:
            return "Glanceable next task and daily progress bar for your Home Screen."
        case .mediumTimeline:
            return "Interactive checklist where you can tap tasks complete right away."
        case .lockScreen:
            return "Circular progress gauge and rectangular next-block widget."
        case .liveActivity:
            return "Real-time countdown in Dynamic Island, StandBy, and Lock Screen."
        }
    }
}

/// Snapshot projection driving the live previews inside `WidgetGalleryGuideView`.
public struct WidgetGallerySnapshotModel: Equatable, Sendable {
    public let tasks: [WidgetTaskSnapshot]
    public let focus: FocusActivitySnapshot
    public let isShowingSamplePreview: Bool

    public init(
        tasks: [WidgetTaskSnapshot],
        focus: FocusActivitySnapshot,
        isShowingSamplePreview: Bool
    ) {
        self.tasks = tasks
        self.focus = focus
        self.isShowingSamplePreview = isShowingSamplePreview
    }

    public var totalCount: Int {
        tasks.count
    }

    public var completedCount: Int {
        tasks.filter(\.isCompleted).count
    }

    public var progressFraction: Double {
        guard !tasks.isEmpty else {
            return 0.0
        }
        return Double(completedCount) / Double(tasks.count)
    }

    public var nextIncompleteTask: WidgetTaskSnapshot? {
        tasks.first(where: { !$0.isCompleted })
    }

    /// Loads live App Group snapshots or falls back to curated sample tasks when empty.
    public static func load(from defaults: NebliiSharedDefaults) -> WidgetGallerySnapshotModel {
        let savedTasks = defaults.loadWidgetTasks()
        let savedFocus = defaults.loadFocusSnapshot()

        let isSample = savedTasks.isEmpty
        let resolvedTasks = isSample ? sampleTasks : savedTasks
        let resolvedFocus = savedFocus ?? sampleFocus
        return WidgetGallerySnapshotModel(
            tasks: resolvedTasks,
            focus: resolvedFocus,
            isShowingSamplePreview: isSample
        )
    }

    public static var sampleTasks: [WidgetTaskSnapshot] {
        [
            WidgetTaskSnapshot(
                id: UUID(),
                title: "Morning routine",
                emoji: "☀️",
                badgeColorHex: NebliiBadgeColor.peach.hexValue,
                section: .morning,
                startTime: nil,
                durationMinutes: 30,
                isCompleted: true
            ),
            WidgetTaskSnapshot(
                id: UUID(),
                title: "Deep work",
                emoji: "🧠",
                badgeColorHex: NebliiBadgeColor.lavender.hexValue,
                section: .morning,
                startTime: nil,
                durationMinutes: 90,
                isCompleted: false
            ),
            WidgetTaskSnapshot(
                id: UUID(),
                title: "Lunch break",
                emoji: "🥗",
                badgeColorHex: NebliiBadgeColor.sage.hexValue,
                section: .day,
                startTime: nil,
                durationMinutes: 45,
                isCompleted: false
            )
        ]
    }

    public static var sampleFocus: FocusActivitySnapshot {
        FocusActivitySnapshot(
            taskID: nil,
            taskTitle: "Deep focus",
            taskEmoji: "🎯",
            totalSeconds: 1_500,
            remainingSeconds: 1_120,
            isRunning: true,
            soundscape: .lofiBeats
        )
    }
}

/// Interactive in-app "Add a Widget" guide (UILand Flow #17).
public struct WidgetGalleryGuideView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss

    private let sharedDefaults: NebliiSharedDefaults
    private let onDismiss: (() -> Void)?

    @State private var selectedFamily: WidgetPreviewFamily = .smallToday
    @State private var snapshotModel: WidgetGallerySnapshotModel
    @State private var liveActivityManager: NebliiLiveActivityManager
    @State private var statusMessage: String?

    public init(
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        liveActivityManager: NebliiLiveActivityManager? = nil,
        onDismiss: (() -> Void)? = nil
    ) {
        self.sharedDefaults = sharedDefaults
        self.onDismiss = onDismiss
        _snapshotModel = State(initialValue: WidgetGallerySnapshotModel.load(from: sharedDefaults))
        _liveActivityManager = State(
            initialValue: liveActivityManager ?? NebliiLiveActivityManager(sharedDefaults: sharedDefaults)
        )
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: NebliiSpacing.lg) {
                headerSection
                familySelector
                previewStage
                instructionsCard
                refreshSection
            }
            .padding(NebliiSpacing.md)
        }
        .background(NebliiColor.canvas.ignoresSafeArea())
        .navigationTitle("Add a Widget")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var headerSection: some View {
        HStack(alignment: .top, spacing: NebliiSpacing.sm) {
            VStack(alignment: .leading, spacing: NebliiSpacing.xxs) {
                Text("Add a Widget")
                    .font(NebliiTypography.displayTitle)
                    .foregroundStyle(NebliiColor.primaryInk)

                Text("Keep your visual timeline and focus timer within reach on Home & Lock Screen.")
                    .font(NebliiTypography.cardSubtitle)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            Spacer(minLength: NebliiSpacing.xs)

            if onDismiss != nil {
                Button {
                    onDismiss?()
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(NebliiColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .background(NebliiColor.elevatedSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close widget guide")
            }
        }
    }

    private var familySelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: NebliiSpacing.xs) {
                ForEach(WidgetPreviewFamily.allCases) { family in
                    let isSelected = selectedFamily == family
                    Button {
                        selectFamily(family)
                    } label: {
                        Text(family.title)
                            .font(NebliiTypography.caption)
                            .fontWeight(isSelected ? .bold : .medium)
                            .foregroundStyle(isSelected ? NebliiColor.invertedInk : NebliiColor.primaryInk)
                            .padding(.horizontal, NebliiSpacing.md)
                            .frame(minHeight: 44)
                            .background(
                                Capsule()
                                    .fill(isSelected ? NebliiColor.periwinkleAccent : NebliiColor.elevatedSurface)
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(
                                        isSelected ? Color.clear : NebliiColor.divider,
                                        lineWidth: 1
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(family.title) widget preview")
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
        }
    }

    private var previewStage: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            HStack {
                Text(selectedFamily.title.uppercased())
                    .font(NebliiTypography.sectionPill)
                    .tracking(0.8)
                    .foregroundStyle(NebliiColor.periwinkleAccent)

                Spacer()

                Text(snapshotModel.isShowingSamplePreview ? "Sample Preview" : "Live Snapshot")
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.secondaryInk)
            }

            HStack {
                Spacer(minLength: 0)
                selectedPreviewCard
                Spacer(minLength: 0)
            }
            .padding(.vertical, NebliiSpacing.sm)

            Text(selectedFamily.subtitle)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
        }
        .padding(NebliiSpacing.md)
        .background(
            NebliiColor.lavenderSurface.opacity(0.65),
            in: RoundedRectangle(cornerRadius: NebliiRadius.card, style: .continuous)
        )
    }

    @ViewBuilder
    private var selectedPreviewCard: some View {
        switch selectedFamily {
        case .smallToday:
            SmallTodayWidgetPreviewCard(model: snapshotModel)
        case .mediumTimeline:
            MediumTimelineWidgetPreviewCard(model: snapshotModel)
        case .lockScreen:
            LockScreenWidgetPreviewCard(model: snapshotModel)
        case .liveActivity:
            LiveActivityWidgetPreviewCard(model: snapshotModel)
        }
    }

    private var instructionsCard: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.sm) {
            Text("How to add on iPhone or iPad")
                .font(NebliiTypography.cardTitle)
                .foregroundStyle(NebliiColor.primaryInk)

            instructionRow(
                step: "1",
                text: "Touch and hold an empty area on your Home Screen or Lock Screen until icons jiggle."
            )
            instructionRow(
                step: "2",
                text: "Tap Edit in the top corner, then choose Add Widget."
            )
            instructionRow(
                step: "3",
                text: "Search for Neblii and select Small, Medium, or Lock Screen."
            )
            instructionRow(
                step: "4",
                text: "Tap tasks right on your widget to check them off without opening the app."
            )
        }
        .padding(NebliiSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nebliiCardStyle()
    }

    private func instructionRow(step: String, text: String) -> some View {
        HStack(alignment: .top, spacing: NebliiSpacing.sm) {
            Text(step)
                .font(NebliiTypography.caption)
                .fontWeight(.bold)
                .foregroundStyle(NebliiColor.periwinkleAccent)
                .frame(width: 24, height: 24)
                .background(NebliiColor.lavenderSurface, in: Circle())
                .accessibilityHidden(true)

            Text(text)
                .font(NebliiTypography.cardSubtitle)
                .foregroundStyle(NebliiColor.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var refreshSection: some View {
        VStack(alignment: .leading, spacing: NebliiSpacing.xs) {
            NebliiPrimaryButton(
                title: "Refresh Widget Snapshot",
                trailingSystemImage: "arrow.clockwise"
            ) {
                refreshSnapshot()
            }
            .accessibilityHint("Reloads Today tasks and Focus timer data for all widgets")

            if let statusMessage {
                Text(statusMessage)
                    .font(NebliiTypography.caption)
                    .foregroundStyle(NebliiColor.success)
                    .accessibilityLabel(statusMessage)
            }
        }
    }

    private func selectFamily(_ family: WidgetPreviewFamily) {
        if reduceMotion {
            selectedFamily = family
        } else {
            withAnimation(.snappy(duration: 0.22)) {
                selectedFamily = family
            }
        }
    }

    private func refreshSnapshot() {
        snapshotModel = WidgetGallerySnapshotModel.load(from: sharedDefaults)
        liveActivityManager.reloadWidgets()
        Task {
            await liveActivityManager.syncFromSharedDefaults()
        }
        statusMessage = "Widget snapshot refreshed (\(snapshotModel.totalCount) tasks ready)."
    }
}
