import SwiftData
import SwiftUI

/// Primary visual focus timer screen with ambient soundscape pill, warm cream progress ring, and session controls.
public struct FocusTimerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<OrbitoaTask> { !$0.isCompleted }, sort: \OrbitoaTask.sortOrder)
    private var activeTasks: [OrbitoaTask]

    @State private var viewModel: FocusTimerViewModel
    @State private var appliedInitialTaskID: UUID?
    private let initialTask: OrbitoaTask?
    private let onSessionCompleted: (FocusSessionRecord) -> Void

    @MainActor
    public init(
        viewModel: FocusTimerViewModel? = nil,
        initialTask: OrbitoaTask? = nil,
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
            VStack(spacing: OrbitoaSpacing.lg) {
                topBar
                headerSection
                FocusTimerCountdownLeafView(viewModel: viewModel)

                if viewModel.displayPhase == .idle {
                    quickPresetStrip
                }

                FocusTimerPrimaryControlsLeafView(viewModel: viewModel)
                secondaryActionsRow

                if viewModel.linkedTask != nil {
                    markTaskCompleteToggle
                }
            }
            .padding(.horizontal, OrbitoaSpacing.md)
            .padding(.vertical, OrbitoaSpacing.md)
        }
        .background(OrbitoaColor.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $bindableModel.isSoundscapePickerPresented) {
            soundscapeSheetContent
        }
        .sheet(isPresented: $bindableModel.isPresetPickerPresented) {
            presetSheetContent
        }
        .sheet(
            isPresented: completionSummaryBinding,
            onDismiss: {
                if viewModel.displayPhase == .completed {
                    viewModel.reset()
                }
            }
        ) {
            completionSheetContent
        }
        .onChange(of: viewModel.displayPhase) { _, newPhase in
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
            if viewModel.displayTaskID != initialTask.id {
                viewModel.configure(for: initialTask)
            }
        }
    }
}

/// Leaf view isolating 1 Hz countdown ring and digit ticks from the parent `FocusTimerView` body.
private struct FocusTimerCountdownLeafView: View {
    let viewModel: FocusTimerViewModel

    var body: some View {
        VStack(spacing: OrbitoaSpacing.lg) {
            FocusRingView(
                progress: viewModel.state.progress,
                emoji: viewModel.state.taskEmoji,
                badgeColor: viewModel.state.badgeColor,
                isRunning: viewModel.state.phase == .running
            )
            .padding(.vertical, OrbitoaSpacing.xs)

            VStack(spacing: OrbitoaSpacing.xxs) {
                Text(viewModel.state.formattedCountdown)
                    .font(OrbitoaTypography.timerDigits)
                    .foregroundStyle(OrbitoaColor.primaryInk)
                    .contentTransition(.numericText())
                    .accessibilityLabel("Remaining time \(viewModel.state.formattedCountdown)")

                if viewModel.state.phase == .paused {
                    Text("Paused")
                        .font(OrbitoaTypography.cardTitle)
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                }
            }
        }
    }
}

/// Leaf view isolating `-5`/`+5` remaining-time enablement from the parent `FocusTimerView` body.
private struct FocusTimerPrimaryControlsLeafView: View {
    let viewModel: FocusTimerViewModel

    var body: some View {
        HStack(spacing: OrbitoaSpacing.md) {
            adjustButton(label: "-5", deltaMinutes: -5, isEnabled: viewModel.canDecreaseTime)

            Button {
                viewModel.togglePlayPause()
            } label: {
                HStack(spacing: OrbitoaSpacing.xs) {
                    Image(systemName: playPauseIconName)
                        .font(.system(size: 16, weight: .bold))
                        .accessibilityHidden(true)

                    Text(playPauseTitle)
                        .font(OrbitoaTypography.ctaLabel)
                }
                .foregroundStyle(OrbitoaColor.invertedInk)
                .frame(maxWidth: .infinity, minHeight: 56)
                .background(Capsule().fill(OrbitoaColor.warmCream))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.displayPhase == .completed)
            .accessibilityLabel(playPauseTitle)

            adjustButton(label: "+5", deltaMinutes: 5, isEnabled: viewModel.canIncreaseTime)
        }
    }

    private func adjustButton(label: String, deltaMinutes: Int, isEnabled: Bool) -> some View {
        Button {
            viewModel.adjustTime(minutes: deltaMinutes)
        } label: {
            Text(label)
                .font(OrbitoaTypography.ctaLabel)
                .foregroundStyle(isEnabled ? OrbitoaColor.primaryInk : OrbitoaColor.tertiaryInk)
                .frame(minWidth: 56, minHeight: 56)
                .background(
                    Circle()
                        .fill(OrbitoaColor.elevatedSurface)
                )
                .overlay(
                    Circle()
                        .strokeBorder(OrbitoaColor.divider, lineWidth: 1.25)
                )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(deltaMinutes < 0 ? "Subtract 5 minutes" : "Add 5 minutes")
    }

    private var playPauseIconName: String {
        viewModel.displayPhase == .running ? "pause.fill" : "play.fill"
    }

    private var playPauseTitle: String {
        switch viewModel.displayPhase {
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

private extension FocusTimerView {
    var soundscapeSheetContent: some View {
        FocusSoundscapeSheet(selectedSoundscape: viewModel.displaySoundscape) { kind in
            viewModel.selectSoundscape(kind)
        }
    }

    var presetSheetContent: some View {
        FocusPresetSheet(
            activeTasks: activeTasks,
            selectedTaskID: viewModel.displayTaskID,
            selectedMinutes: viewModel.displayPlannedMinutes,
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
                badgeColor: viewModel.state.badgeColor
            ) {
                viewModel.reset()
            }
        }
    }

    var topBar: some View {
        OrbitoaGlassEffectContainer(spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                Button {
                    viewModel.isSoundscapePickerPresented = true
                } label: {
                    HStack(spacing: OrbitoaSpacing.xs) {
                        Text("♪ \(viewModel.displaySoundscape.displayName)")
                            .font(OrbitoaTypography.caption.weight(.semibold))
                            .foregroundStyle(OrbitoaColor.primaryInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)

                        FocusEqualizerView(isAnimating: viewModel.isSoundscapeActive)
                    }
                    .padding(.horizontal, OrbitoaSpacing.md)
                    .frame(minHeight: 44)
                    .orbitoaGlassCapsule(isInteractive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ambient soundscape: \(viewModel.displaySoundscape.displayName)")
                .accessibilityHint("Opens soundscape picker")

                Spacer()

                Button {
                    viewModel.isPresetPickerPresented = true
                } label: {
                    Image(systemName: "timer")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .frame(width: 44, height: 44)
                        .orbitoaGlassCircle(isInteractive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose task or focus preset")
                .accessibilityHint("Opens preset durations and active tasks")
            }
        }
    }

    var headerSection: some View {
        VStack(spacing: OrbitoaSpacing.xxs) {
            Text(viewModel.displayTaskTitle)
                .font(OrbitoaTypography.displayTitle)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .multilineTextAlignment(.center)

            Text(viewModel.subtitleText)
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(.top, OrbitoaSpacing.xs)
    }

    var quickPresetStrip: some View {
        HStack(spacing: OrbitoaSpacing.xs) {
            ForEach(FocusTimerEngine.quickPresetMinutes, id: \.self) { minutes in
                let isSelected = viewModel.displayTaskID == nil
                    && viewModel.displayPlannedMinutes == minutes
                Button {
                    viewModel.configureQuickSession(
                        title: "Focus session",
                        emoji: "🎯",
                        minutes: minutes
                    )
                } label: {
                    Text("\(minutes)m")
                        .font(OrbitoaTypography.caption.weight(.bold))
                        .foregroundStyle(isSelected ? OrbitoaColor.invertedInk : OrbitoaColor.primaryInk)
                        .padding(.horizontal, OrbitoaSpacing.md)
                        .frame(minHeight: 44)
                        .background(
                            Capsule()
                                .fill(isSelected ? OrbitoaColor.warmCream : OrbitoaColor.oledElevated)
                        )
                        .overlay(
                            Capsule()
                                .strokeBorder(isSelected ? Color.clear : OrbitoaColor.divider, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(minutes) minute preset")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
    }

    var secondaryActionsRow: some View {
        HStack(spacing: OrbitoaSpacing.sm) {
            OrbitoaSecondaryButton(
                title: "Reset",
                leadingSystemImage: "arrow.counterclockwise"
            ) {
                viewModel.reset()
            }
            .frame(maxWidth: .infinity)

            OrbitoaSecondaryButton(
                title: "Complete",
                leadingSystemImage: "checkmark.circle"
            ) {
                guard viewModel.displayPhase != .completed else {
                    return
                }
                let record = viewModel.finishSession(
                    in: modelContext,
                    markTaskComplete: viewModel.markTaskCompleteOnFinish
                )
                onSessionCompleted(record)
            }
            .frame(maxWidth: .infinity)
            .disabled(viewModel.displayPhase == .completed)
            .opacity(viewModel.displayPhase == .completed ? 0.5 : 1.0)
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
                .font(OrbitoaTypography.cardSubtitle)
                .foregroundStyle(OrbitoaColor.secondaryInk)
        }
        .tint(OrbitoaColor.warmCream)
        .padding(.horizontal, OrbitoaSpacing.md)
        .frame(minHeight: 44)
        .orbitoaCardStyle()
    }
}