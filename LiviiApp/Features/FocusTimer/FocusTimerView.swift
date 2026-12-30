import SwiftData
import SwiftUI

/// Pure-black OLED Focus timer screen with Tune in menu, Start focus presets, interactive dial, and active ring.
public struct FocusTimerView: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(filter: #Predicate<LiviiTask> { !$0.isCompleted }, sort: \LiviiTask.sortOrder)
    private var activeTasks: [LiviiTask]

    @AppStorage("livii.focus.soundscape") private var storedSoundscape: SoundscapeKind = .lofiBeats
    @AppStorage("livii.focus.markComplete") private var storedMarkComplete = true
    @AppStorage("livii.focus.autoplayMusic") private var storedAutoplayMusic = true
    @AppStorage("livii.focus.alarmEnabled") private var storedAlarmEnabled = false
    @State private var hasRestoredPreferences = false
    @State private var viewModel: FocusTimerViewModel
    @State private var appliedInitialTaskID: UUID?
    private let initialTask: LiviiTask?
    private let onSessionCompleted: (FocusSessionRecord) -> Void

    private static let tuneInOptions: [(label: String, kind: SoundscapeKind)] = [
        ("Lo-Fi", .lofiBeats),
        ("Celestial", .rainOnWindow),
        ("Groovy Beats", .brownNoise),
        ("Livii Town", .forestBreeze),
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
        initialTask: LiviiTask? = nil,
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

            VStack(spacing: LiviiSpacing.lg) {
                topBar
                    .padding(.top, LiviiSpacing.xs)

                Spacer(minLength: 0)

                headerSection

                if viewModel.displayPhase == .idle {
                    idleStageContent
                } else {
                    FocusTimerActiveLeafView(
                        viewModel: viewModel,
                        onComplete: { finishActiveSession() }
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, LiviiSpacing.lg)
            .padding(.bottom, LiviiSpacing.md)
            .transaction { transaction in
                transaction.animation = nil
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                viewModel.reconcileElapsedTime()
            }
        }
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
        .onAppear {
            if !hasRestoredPreferences {
                if viewModel.displayPhase == .idle, viewModel.displaySoundscape != storedSoundscape {
                    viewModel.selectSoundscape(storedSoundscape)
                }
                viewModel.markTaskCompleteOnFinish = storedMarkComplete
                viewModel.autoplayMusic = storedAutoplayMusic
                viewModel.alarmEnabled = storedAlarmEnabled
                hasRestoredPreferences = true
            }
        }
        .onChange(of: viewModel.displaySoundscape) { _, newValue in storedSoundscape = newValue }
        .onChange(of: viewModel.markTaskCompleteOnFinish) { _, newValue in storedMarkComplete = newValue }
        .onChange(of: viewModel.autoplayMusic) { _, newValue in storedAutoplayMusic = newValue }
        .onChange(of: viewModel.alarmEnabled) { _, newValue in storedAlarmEnabled = newValue }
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

private extension FocusTimerView {
    var ambientBackground: some View {
        let glowColor = viewModel.displayPhase == .idle
            ? LiviiColor.cosmicLatte.opacity(0.08)
            : LiviiColor.cosmicLatte.opacity(0.12)

        return ZStack {
            LiviiColor.canvas.ignoresSafeArea()
            if !reduceTransparency {
                RadialGradient(
                    colors: [
                        glowColor,
                        LiviiColor.cosmicLatte.opacity(0.03),
                        Color.clear
                    ],
                    center: .top,
                    startRadius: 20,
                    endRadius: 420
                )
                .ignoresSafeArea()
            }
        }
    }

    var topBar: some View {
        GlassEffectContainer(spacing: LiviiSpacing.sm) {
            HStack(spacing: LiviiSpacing.sm) {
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
                    .accessibilityHidden(true)
                Text("Tune in")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(LiviiColor.primaryInk)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .contentShape(Capsule())
            .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Capsule())
            .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Capsule())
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
                    .accessibilityHidden(true)
                Text("Start focus")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(LiviiColor.primaryInk)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .contentShape(Capsule())
            .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Capsule())
            .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Capsule())
        }
        .accessibilityLabel("Start focus presets")
    }

    var alarmButton: some View {
        Button {
            viewModel.isAlarmSheetPresented = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: viewModel.alarmEnabled ? "alarm.fill" : "alarm")
                    .font(.system(size: 14, weight: .semibold))
                Text(viewModel.alarmEnabled ? "On" : "Off")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(LiviiColor.primaryInk)
            .padding(.horizontal, 16)
            .frame(height: 44)
            .contentShape(Capsule())
            .background(reduceTransparency ? LiviiColor.oledElevated : .clear, in: Capsule())
            .glassEffect(reduceTransparency ? .identity : .regular.interactive(), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Focus end alarm: \(viewModel.alarmEnabled ? "On" : "Off")")
    }

    var headerSection: some View {
        let isIdle = viewModel.displayPhase == .idle
        return VStack(spacing: 6) {
            Text(viewModel.displayTaskTitle)
                .font(LiviiTypography.outfit(size: 34, weight: .medium, relativeTo: .largeTitle))
                .foregroundStyle(LiviiColor.primaryInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)

            Text(isIdle ? " " : viewModel.activeSessionTimeRangeText)
                .font(.system(size: 15, weight: .medium).monospacedDigit())
                .foregroundStyle(LiviiColor.secondaryInk)
                .opacity(isIdle ? 0 : 1)
                .accessibilityHidden(isIdle)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 102, alignment: .bottom)
    }

    var idleStageContent: some View {
        VStack(spacing: LiviiSpacing.lg) {
            FocusDialView(minutes: viewModel.displayPlannedMinutes) { newMinutes in
                viewModel.configureQuickSession(
                    title: viewModel.linkedTask?.title ?? "Focus",
                    emoji: viewModel.linkedTask?.emoji ?? "⏳",
                    minutes: newMinutes
                )
            }

            VStack(spacing: 0) {
                idleStartButton
                    .padding(.top, LiviiSpacing.lg)
            }
            .frame(height: 184, alignment: .top)
        }
    }

    var idleStartButton: some View {
        Button {
            viewModel.togglePlayPause()
        } label: {
            HStack(spacing: 10) {
                Text("Start")
                    .font(.system(size: 16, weight: .bold))
                Image(systemName: "play.fill")
                    .font(.system(size: 14, weight: .bold))
            }
            .foregroundStyle(LiviiColor.primaryInk)
            .frame(width: 156, height: 52)
            .background(LiviiColor.warmCreamSoft, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(LiviiColor.hairlineBorder, lineWidth: 1)
            )
            .contentShape(Capsule())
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

#Preview("Focus — Idle") {
    let idleState = FocusTimerState(
        taskTitle: "Organize the desk surface",
        taskEmoji: "🖥️",
        badgeColor: .sky,
        totalSeconds: 900,
        remainingSeconds: 900,
        phase: .idle
    )
    FocusTimerView(viewModel: FocusTimerViewModel(initialState: idleState))
        .preferredColorScheme(.dark)
}

#Preview("Focus — Running") {
    let runningState = FocusTimerState(
        taskTitle: "Organize the desk surface",
        taskEmoji: "🖥️",
        badgeColor: .sky,
        totalSeconds: 900,
        remainingSeconds: 892,
        elapsedSeconds: 8,
        phase: .running
    )
    FocusTimerView(viewModel: FocusTimerViewModel(initialState: runningState))
        .preferredColorScheme(.dark)
}

#Preview("Focus — Paused") {
    let pausedState = FocusTimerState(
        taskTitle: "Organize the desk surface",
        taskEmoji: "🖥️",
        badgeColor: .sky,
        totalSeconds: 900,
        remainingSeconds: 761,
        elapsedSeconds: 139,
        phase: .paused
    )
    FocusTimerView(viewModel: FocusTimerViewModel(initialState: pausedState))
        .preferredColorScheme(.dark)
}
