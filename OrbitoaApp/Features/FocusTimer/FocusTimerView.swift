import SwiftData
import SwiftUI

/// Primary visual focus timer screen with ambient soundscape pill, periwinkle progress ring, and session controls.
public struct FocusTimerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<YolloaTask> { !$0.isCompleted }, sort: \YolloaTask.sortOrder)
    private var activeTasks: [YolloaTask]

    @State private var viewModel: FocusTimerViewModel
    @State private var appliedInitialTaskID: UUID?
    private let initialTask: YolloaTask?
    private let onSessionCompleted: (FocusSessionRecord) -> Void

    @MainActor
    public init(
        viewModel: FocusTimerViewModel? = nil,
        initialTask: YolloaTask? = nil,
        onSessionCompleted: @escaping (FocusSessionRecord) -> Void = { _ in }
    ) {
        if let viewModel {
            _viewModel = State(initialValue: viewModel)
            _appliedInitialTaskID = State(initialValue: nil)
        } else {
            _viewModel = State(initialValue: FocusTimerViewModel(initialTask: initialTask))
            _appliedInitialTaskID = State(initialValue: initialTask?.id)
        }
        self.initialTask = initialTask
        self.onSessionCompleted = onSessionCompleted
    }

    public var body: some View {
        @Bindable var bindableModel = viewModel

        ScrollView {
            VStack(spacing: YolloaSpacing.lg) {
                topBar
                headerSection
                ringSection
                countdownSection

                if viewModel.state.phase == .idle {
                    quickPresetStrip
                }

                primaryControlsRow
                secondaryActionsRow

                if viewModel.linkedTask != nil {
                    markTaskCompleteToggle
                }
            }
            .padding(.horizontal, YolloaSpacing.md)
            .padding(.vertical, YolloaSpacing.md)
        }
        .background(YolloaColor.canvas.ignoresSafeArea())
        .sheet(isPresented: $bindableModel.isSoundscapePickerPresented) {
            soundscapeSheetContent
        }
        .sheet(isPresented: $bindableModel.isPresetPickerPresented) {
            presetSheetContent
        }
        .sheet(
            isPresented: completionSummaryBinding,
            onDismiss: {
                if viewModel.state.phase == .completed {
                    viewModel.reset()
                }
            }
        ) {
            completionSheetContent
        }
        .onChange(of: viewModel.state.phase) { _, newPhase in
            if newPhase == .completed, viewModel.lastCompletedRecord == nil {
                let record = viewModel.finishSession(
                    in: modelContext,
                    markTaskComplete: viewModel.markTaskCompleteOnFinish
                )
                onSessionCompleted(record)
            }
        }
        .task(id: initialTask?.id) {
            guard let initialTask, appliedInitialTaskID != initialTask.id else {
                return
            }
            appliedInitialTaskID = initialTask.id
            if viewModel.state.taskID != initialTask.id {
                viewModel.configure(for: initialTask)
            }
        }
    }
}

private extension FocusTimerView {
    var soundscapeSheetContent: some View {
        FocusSoundscapeSheet(selectedSoundscape: viewModel.state.soundscape) { kind in
            viewModel.selectSoundscape(kind)
        }
    }

    var presetSheetContent: some View {
        FocusPresetSheet(
            activeTasks: activeTasks,
            selectedTaskID: viewModel.state.taskID,
            selectedMinutes: viewModel.state.plannedMinutes,
            onSelectPreset: { minutes in
                viewModel.configureQuickSession(
                    title: "Focus session",
                    emoji: "🎯",
                    minutes: minutes
                )
            },
            onSelectTask: { task in
                viewModel.configure(for: task)
            }
        )
    }

    @ViewBuilder
    var completionSheetContent: some View {
        if let record = viewModel.lastCompletedRecord {
            FocusCompletionView(
                record: record,
                badgeColor: viewModel.state.badgeColor,
                didUnlockDeepDiver: viewModel.didNewlyUnlockDeepDiver
            ) {
                viewModel.reset()
            }
        }
    }

    var topBar: some View {
        HStack(spacing: YolloaSpacing.sm) {
            Button {
                viewModel.isSoundscapePickerPresented = true
            } label: {
                HStack(spacing: YolloaSpacing.xs) {
                    Text("♪ \(viewModel.state.soundscape.displayName)")
                        .font(YolloaTypography.caption.weight(.semibold))
                        .foregroundStyle(YolloaColor.primaryInk)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)

                    FocusEqualizerView(isAnimating: viewModel.isSoundscapeActive)
                }
                .padding(.horizontal, YolloaSpacing.md)
                .frame(minHeight: 44)
                .yolloaGlassSurface(cornerRadius: YolloaRadius.pill)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Ambient soundscape: \(viewModel.state.soundscape.displayName)")
            .accessibilityHint("Opens soundscape picker")

            Spacer()

            Button {
                viewModel.isPresetPickerPresented = true
            } label: {
                Image(systemName: "timer")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(YolloaColor.primaryInk)
                    .frame(width: 44, height: 44)
                    .yolloaGlassSurface(cornerRadius: YolloaRadius.pill)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose task or focus preset")
            .accessibilityHint("Opens preset durations and active tasks")
        }
    }

    var headerSection: some View {
        VStack(spacing: YolloaSpacing.xxs) {
            Text(viewModel.state.taskTitle)
                .font(YolloaTypography.displayTitle)
                .foregroundStyle(YolloaColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(viewModel.subtitleText)
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(.top, YolloaSpacing.xs)
    }

    var ringSection: some View {
        FocusRingView(
            progress: viewModel.state.progress,
            emoji: viewModel.state.taskEmoji,
            badgeColor: viewModel.state.badgeColor,
            isRunning: viewModel.state.phase == .running
        )
        .padding(.vertical, YolloaSpacing.xs)
    }

    var countdownSection: some View {
        VStack(spacing: YolloaSpacing.xxs) {
            Text(viewModel.state.formattedCountdown)
                .font(YolloaTypography.timerDigits)
                .foregroundStyle(YolloaColor.primaryInk)
                .contentTransition(.numericText())
                .accessibilityLabel("Remaining time \(viewModel.state.formattedCountdown)")

            if viewModel.state.phase == .paused {
                Text("Paused")
                    .font(YolloaTypography.caption)
                    .foregroundStyle(YolloaColor.secondaryInk)
            }
        }
    }

    var quickPresetStrip: some View {
        HStack(spacing: YolloaSpacing.xs) {
            ForEach(FocusTimerEngine.quickPresetMinutes, id: \.self) { minutes in
                let isSelected = viewModel.state.taskID == nil
                    && viewModel.state.plannedMinutes == minutes
                Button {
                    viewModel.configureQuickSession(
                        title: "Focus session",
                        emoji: "🎯",
                        minutes: minutes
                    )
                } label: {
                    Text("\(minutes)m")
                        .font(YolloaTypography.caption.weight(.bold))
                        .foregroundStyle(isSelected ? YolloaColor.invertedInk : YolloaColor.primaryInk)
                        .padding(.horizontal, YolloaSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule()
                                .fill(isSelected ? YolloaColor.periwinkleAccent : YolloaColor.lavenderSurface)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(minutes) minute preset")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    var primaryControlsRow: some View {
        HStack(spacing: YolloaSpacing.md) {
            adjustButton(label: "-5", deltaMinutes: -5, isEnabled: viewModel.canDecreaseTime)

            Button {
                viewModel.togglePlayPause()
            } label: {
                HStack(spacing: YolloaSpacing.xs) {
                    Image(systemName: playPauseIconName)
                        .font(.system(size: 16, weight: .bold))
                        .accessibilityHidden(true)

                    Text(playPauseTitle)
                        .font(YolloaTypography.ctaLabel)
                }
                .foregroundStyle(YolloaColor.invertedInk)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Capsule().fill(YolloaColor.primaryInk))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.state.phase == .completed)
            .accessibilityLabel(playPauseTitle)

            adjustButton(label: "+5", deltaMinutes: 5, isEnabled: viewModel.canIncreaseTime)
        }
    }

    func adjustButton(label: String, deltaMinutes: Int, isEnabled: Bool) -> some View {
        Button {
            viewModel.adjustTime(minutes: deltaMinutes)
        } label: {
            Text(label)
                .font(YolloaTypography.ctaLabel)
                .foregroundStyle(isEnabled ? YolloaColor.primaryInk : YolloaColor.tertiaryInk)
                .frame(minWidth: 56, minHeight: 56)
                .background(
                    Circle()
                        .fill(YolloaColor.elevatedSurface)
                )
                .overlay(
                    Circle()
                        .strokeBorder(YolloaColor.divider, lineWidth: 1.25)
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(deltaMinutes < 0 ? "Subtract 5 minutes" : "Add 5 minutes")
    }

    var secondaryActionsRow: some View {
        HStack(spacing: YolloaSpacing.sm) {
            YolloaSecondaryButton(
                title: "Reset",
                leadingSystemImage: "arrow.counterclockwise"
            ) {
                viewModel.reset()
            }

            YolloaSecondaryButton(
                title: "Complete",
                leadingSystemImage: "checkmark.circle"
            ) {
                guard viewModel.state.phase != .completed else {
                    return
                }
                let record = viewModel.finishSession(
                    in: modelContext,
                    markTaskComplete: viewModel.markTaskCompleteOnFinish
                )
                onSessionCompleted(record)
            }
            .disabled(viewModel.state.phase == .completed)
            .opacity(viewModel.state.phase == .completed ? 0.5 : 1.0)
        }
    }

    var completionSummaryBinding: Binding<Bool> {
        Binding(
            get: {
                viewModel.isShowingCompletionSummary && viewModel.lastCompletedRecord != nil
            },
            set: { isPresented in
                viewModel.isShowingCompletionSummary = isPresented
            }
        )
    }

    var markTaskCompleteToggle: some View {
        @Bindable var bindableModel = viewModel
        return Toggle(isOn: $bindableModel.markTaskCompleteOnFinish) {
            Text("Mark task complete on finish")
                .font(YolloaTypography.cardSubtitle)
                .foregroundStyle(YolloaColor.secondaryInk)
        }
        .tint(YolloaColor.periwinkleAccent)
        .padding(.horizontal, YolloaSpacing.md)
        .frame(minHeight: 44)
        .yolloaCardStyle()
    }

    var playPauseIconName: String {
        viewModel.state.phase == .running ? "pause.fill" : "play.fill"
    }

    var playPauseTitle: String {
        switch viewModel.state.phase {
        case .idle:
            return "Start"
        case .running:
            return "Pause"
        case .paused:
            return "Resume"
        case .completed:
            return "Done"
        }
    }
}
