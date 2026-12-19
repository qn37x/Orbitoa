import SwiftData
import SwiftUI

/// Pure-black OLED Focus timer screen with Tune in menu, Start focus presets, interactive dial, and active ring.
public struct FocusTimerView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(filter: #Predicate<OrbitoaTask> { !$0.isCompleted }, sort: \OrbitoaTask.sortOrder)
    private var activeTasks: [OrbitoaTask]

    @State private var viewModel: FocusTimerViewModel
    @State private var appliedInitialTaskID: UUID?
    private let initialTask: OrbitoaTask?
    private let onSessionCompleted: (FocusSessionRecord) -> Void

    private static let tuneInOptions: [(label: String, kind: SoundscapeKind)] = [
        ("Lo-Fi", .lofiBeats),
        ("Celestial", .rainOnWindow),
        ("Groovy Beats", .brownNoise),
        ("Orbitoa Town", .forestBreeze),
        ("Acoustic", .softPiano),
        ("No music", .silence)
    ]

    private struct StartFocusPreset {
        let label: String
        let minutes: Int
        let symbol: String
    }

    private static let startFocusPresets: [StartFocusPreset] = [
        StartFocusPreset(label: "5 min", minutes: 5, symbol: "5.arrow.trianglehead.clockwise"),
        StartFocusPreset(label: "10 min", minutes: 10, symbol: "10.arrow.trianglehead.clockwise"),
        StartFocusPreset(label: "15 min", minutes: 15, symbol: "15.arrow.trianglehead.clockwise"),
        StartFocusPreset(label: "30 min", minutes: 30, symbol: "30.arrow.trianglehead.clockwise"),
        StartFocusPreset(label: "45 min", minutes: 45, symbol: "45.arrow.trianglehead.clockwise"),
        StartFocusPreset(label: "1 hr", minutes: 60, symbol: "60.arrow.trianglehead.clockwise")
    ]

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

        ZStack(alignment: .top) {
            ambientBackground

            VStack(spacing: OrbitoaSpacing.lg) {
                topBar
                    .padding(.top, OrbitoaSpacing.xs)

                Spacer(minLength: OrbitoaSpacing.xs)

                headerSection

                if viewModel.displayPhase == .idle {
                    FocusDialView(minutes: viewModel.displayPlannedMinutes) { newMinutes in
                        viewModel.configureQuickSession(
                            title: viewModel.linkedTask?.title ?? "Focus",
                            emoji: viewModel.linkedTask?.emoji ?? "⏳",
                            minutes: newMinutes
                        )
                    }
                    .padding(.vertical, OrbitoaSpacing.sm)

                    idleStartButton
                } else {
                    FocusTimerActiveLeafView(
                        viewModel: viewModel,
                        onComplete: { finishActiveSession() }
                    )
                }

                Spacer(minLength: OrbitoaSpacing.xl)
            }
            .padding(.horizontal, OrbitoaSpacing.md)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $bindableModel.isCustomDurationPresented) {
            FocusCustomDurationSheet(initialMinutes: viewModel.displayPlannedMinutes) { customMinutes in
                viewModel.configureQuickSession(
                    title: viewModel.linkedTask?.title ?? "Focus",
                    emoji: viewModel.linkedTask?.emoji ?? "⏳",
                    minutes: customMinutes
                )
                viewModel.togglePlayPause()
            }
            .presentationDetents([.height(340)])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $bindableModel.isAlarmSheetPresented) {
            FocusAlarmSheet(alarmEnabled: $bindableModel.alarmEnabled)
                .presentationDetents([.height(340)])
                .presentationDragIndicator(.visible)
        }
        .sheet(
            isPresented: completionSummaryBinding,
            onDismiss: {
                if viewModel.displayPhase == .completed {
                    viewModel.reset()
                }
            },
            content: {
                if let record = viewModel.lastCompletedRecord {
                    FocusCompletionView(record: record, badgeColor: viewModel.state.badgeColor) {
                        viewModel.reset()
                    }
                }
            }
        )
        .onChange(of: viewModel.displayPhase) { _, newPhase in
            if newPhase == .completed, viewModel.lastCompletedRecord == nil {
                finishActiveSession()
            }
        }
        .task(id: initialTask?.id) {
            guard let initialTask, appliedInitialTaskID != initialTask.id else { return }
            appliedInitialTaskID = initialTask.id
            if viewModel.displayTaskID != initialTask.id {
                viewModel.configure(for: initialTask)
            }
        }
    }
}

private struct FocusTimerActiveLeafView: View {
    let viewModel: FocusTimerViewModel
    let onComplete: () -> Void

    var body: some View {
        VStack(spacing: OrbitoaSpacing.lg) {
            FocusRingView(
                progress: viewModel.state.progress,
                emoji: viewModel.state.taskEmoji,
                badgeColor: viewModel.state.badgeColor,
                isRunning: viewModel.state.phase == .running
            )

            Text(viewModel.state.formattedCountdown)
                .font(OrbitoaTypography.timerDigits)
                .foregroundStyle(OrbitoaColor.primaryInk)
                .contentTransition(.numericText())
                .accessibilityLabel("Remaining time \(viewModel.state.formattedCountdown)")

            HStack(spacing: OrbitoaSpacing.lg) {
                if viewModel.state.phase == .paused {
                    Text("Paused")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                }

                Button {
                    viewModel.togglePlayPause()
                } label: {
                    Image(systemName: viewModel.state.phase == .running ? "pause.fill" : "play.fill")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(OrbitoaColor.invertedInk)
                        .frame(width: 96, height: 52)
                        .background(OrbitoaColor.warmCream, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(viewModel.state.phase == .running ? "Pause focus" : "Resume focus")
            }

            HStack(spacing: OrbitoaSpacing.md) {
                Button {
                    viewModel.reset()
                } label: {
                    Label("Reset", systemImage: "arrow.counterclockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.secondaryInk)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(OrbitoaColor.oledElevated, in: Capsule())
                }
                .buttonStyle(.plain)

                Button(action: onComplete) {
                    Label("Complete", systemImage: "checkmark.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(OrbitoaColor.primaryInk)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(OrbitoaColor.oledElevated, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private extension FocusTimerView {
    var ambientBackground: some View {
        ZStack {
            OrbitoaColor.canvas.ignoresSafeArea()
            RadialGradient(
                colors: [
                    OrbitoaColor.warmCream.opacity(0.14),
                    OrbitoaColor.warmCream.opacity(0.03),
                    Color.clear
                ],
                center: .top,
                startRadius: 20,
                endRadius: 420
            )
            .ignoresSafeArea()
        }
    }

    var topBar: some View {
        OrbitoaGlassEffectContainer(spacing: OrbitoaSpacing.sm) {
            HStack(spacing: OrbitoaSpacing.sm) {
                tuneInMenu
                Spacer()
                if viewModel.displayPhase == .idle {
                    startFocusMenu
                } else {
                    alarmButton
                }
            }
        }
    }

    var tuneInMenu: some View {
        Menu {
            ForEach(Self.tuneInOptions, id: \.label) { option in
                Button {
                    viewModel.selectSoundscape(option.kind)
                } label: {
                    if viewModel.displaySoundscape == option.kind {
                        Label(option.label, systemImage: "checkmark")
                    } else {
                        Text(option.label)
                    }
                }
            }

            Divider()

            Section("Autoplay music") {
                Button {
                    viewModel.autoplayMusic = true
                } label: {
                    if viewModel.autoplayMusic {
                        Label("On", systemImage: "checkmark")
                    } else {
                        Text("On")
                    }
                }

                Button {
                    viewModel.autoplayMusic = false
                } label: {
                    if !viewModel.autoplayMusic {
                        Label("Off", systemImage: "checkmark")
                    } else {
                        Text("Off")
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "music.note")
                    .font(.system(size: 14, weight: .semibold))
                Text("Tune in")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .orbitoaGlassCapsule(isInteractive: true)
        }
        .accessibilityLabel("Tune in, soundscape menu")
    }

    var startFocusMenu: some View {
        Menu {
            ForEach(Self.startFocusPresets, id: \.minutes) { preset in
                Button {
                    viewModel.configureQuickSession(
                        title: viewModel.linkedTask?.title ?? "Focus",
                        emoji: viewModel.linkedTask?.emoji ?? "⏳",
                        minutes: preset.minutes
                    )
                    viewModel.togglePlayPause()
                } label: {
                    Label(preset.label, systemImage: preset.symbol)
                }
            }

            Button {
                viewModel.isCustomDurationPresented = true
            } label: {
                Label("Custom", systemImage: "slider.horizontal.3")
            }

            if !activeTasks.isEmpty {
                Divider()
                Menu("Tasks") {
                    ForEach(activeTasks.prefix(8)) { task in
                        Button {
                            viewModel.configure(for: task)
                        } label: {
                            Text("\(task.emoji) \(task.title)")
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "timer")
                    .font(.system(size: 14, weight: .semibold))
                Text("Start focus")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .orbitoaGlassCapsule(isInteractive: true)
        }
        .accessibilityLabel("Start focus presets")
    }

    var alarmButton: some View {
        Button {
            viewModel.isAlarmSheetPresented = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "alarm")
                    .font(.system(size: 14, weight: .semibold))
                Text(viewModel.alarmEnabled ? "On" : "Off")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(OrbitoaColor.primaryInk)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .orbitoaGlassCapsule(isInteractive: true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Focus end alarm: \(viewModel.alarmEnabled ? "On" : "Off")")
    }

    var headerSection: some View {
        VStack(spacing: 6) {
            Text(viewModel.displayTaskTitle)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(OrbitoaColor.primaryInk)
                .multilineTextAlignment(.center)

            if viewModel.displayPhase != .idle {
                Text(viewModel.activeSessionTimeRangeText)
                    .font(.system(size: 15, weight: .medium).monospacedDigit())
                    .foregroundStyle(OrbitoaColor.secondaryInk)
            }
        }
    }

    var idleStartButton: some View {
        Button {
            viewModel.togglePlayPause()
        } label: {
            HStack(spacing: 10) {
                Text("Start")
                    .font(.system(size: 18, weight: .semibold))
                Image(systemName: "play.fill")
                    .font(.system(size: 15, weight: .bold))
            }
            .foregroundStyle(OrbitoaColor.invertedInk)
            .frame(width: 164, height: 52)
            .background(OrbitoaColor.warmCream, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start focus session")
    }

    var completionSummaryBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isShowingCompletionSummary && viewModel.lastCompletedRecord != nil },
            set: { viewModel.isShowingCompletionSummary = $0 }
        )
    }

    func finishActiveSession() {
        guard viewModel.displayPhase != .completed || viewModel.lastCompletedRecord == nil else { return }
        let record = viewModel.finishSession(
            in: modelContext,
            markTaskComplete: viewModel.markTaskCompleteOnFinish
        )
        onSessionCompleted(record)
    }
}
