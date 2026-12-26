import Foundation
import Observation
import SwiftData

/// Thread-safe handle cancelling any active timer loop task upon replacement or deallocation.
private final class FocusTimerLoopBox: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?

    func replace(with newTask: Task<Void, Never>?) {
        lock.withLock {
            task?.cancel()
            task = newTask
        }
    }

    deinit {
        lock.withLock {
            task?.cancel()
            task = nil
        }
    }
}

/// ViewModel driving visual focus timer countdowns, soundscape playback, and SwiftData session persistence.
@Observable
@MainActor
public final class FocusTimerViewModel {
    /// Interval in seconds between periodic `UserDefaults` snapshot writes during active ticks.
    public static let snapshotPersistIntervalSeconds = 15

    private static let timeRangeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH.mm"
        return formatter
    }()

    private static let liveClockFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "h:mm a"
        return formatter
    }()

    public private(set) var state: FocusTimerState {
        didSet {
            if displayPhase != state.phase { displayPhase = state.phase }
            if displaySoundscape != state.soundscape { displaySoundscape = state.soundscape }
            if displayTaskTitle != state.taskTitle { displayTaskTitle = state.taskTitle }
            if displayPlannedMinutes != state.plannedMinutes { displayPlannedMinutes = state.plannedMinutes }
            if displayTaskID != state.taskID { displayTaskID = state.taskID }
        }
    }
    public private(set) var displayPhase: FocusTimerPhase
    public private(set) var displaySoundscape: SoundscapeKind
    public private(set) var displayTaskTitle: String
    public private(set) var displayPlannedMinutes: Int
    public private(set) var displayTaskID: UUID?
    public private(set) var sessionStartedAt: Date?
    public private(set) var lastCompletedRecord: FocusSessionRecord?
    public private(set) var taskTimeRangeText: String?
    public private(set) var linkedTask: NebliiTask?
    public private(set) var persistenceErrorMessage: String?

    public var markTaskCompleteOnFinish = true
    public var autoplayMusic = true
    public var alarmEnabled = false
    public var isSoundscapePickerPresented = false
    public var isPresetPickerPresented = false
    public var isCustomDurationPresented = false
    public var isAlarmSheetPresented = false
    public var isShowingCompletionSummary = false

    private let soundscapeService: any FocusSoundscapePlaying
    private let sharedDefaults: NebliiSharedDefaults
    private let tickNanoseconds: UInt64
    private let now: () -> Date
    private let loopBox = FocusTimerLoopBox()
    private var targetEndDate: Date?

    public init(
        initialState: FocusTimerState? = nil,
        initialTask: NebliiTask? = nil,
        soundscapeService: any FocusSoundscapePlaying = FocusSoundscapeService(),
        sharedDefaults: NebliiSharedDefaults = NebliiSharedDefaults(),
        tickNanoseconds: UInt64 = 1_000_000_000,
        now: @escaping () -> Date = { Date() }
    ) {
        let resolvedState: FocusTimerState
        if let initialState {
            resolvedState = initialState
            self.linkedTask = initialTask
            self.taskTimeRangeText = initialTask.flatMap {
                Self.formattedTimeRange(startTime: $0.startTime, endTime: $0.endTime)
            }
        } else if let initialTask {
            resolvedState = Self.makeTaskState(for: initialTask, soundscape: .lofiBeats)
            self.linkedTask = initialTask
            self.taskTimeRangeText = Self.formattedTimeRange(
                startTime: initialTask.startTime,
                endTime: initialTask.endTime
            )
        } else {
            resolvedState = FocusTimerState(
                taskTitle: "Focus",
                taskEmoji: "⏳",
                badgeColor: .cream,
                totalSeconds: 1_800,
                soundscape: .lofiBeats
            )
            self.linkedTask = nil
            self.taskTimeRangeText = nil
        }
        self.state = resolvedState
        self.displayPhase = resolvedState.phase
        self.displaySoundscape = resolvedState.soundscape
        self.displayTaskTitle = resolvedState.taskTitle
        self.displayPlannedMinutes = resolvedState.plannedMinutes
        self.displayTaskID = resolvedState.taskID
        self.soundscapeService = soundscapeService
        self.sharedDefaults = sharedDefaults
        self.tickNanoseconds = max(1_000_000, tickNanoseconds)
        self.now = now
    }

    /// Editorial subtitle showing the task's scheduled range or planned focus duration.
    public var subtitleText: String {
        if let taskTimeRangeText, !taskTimeRangeText.isEmpty {
            return taskTimeRangeText
        }
        return "\(displayPlannedMinutes) min focus"
    }

    /// Live session start-to-end range shown during running or paused focus (e.g. `2:38 AM → 3:23 AM`).
    public var activeSessionTimeRangeText: String {
        let start = sessionStartedAt ?? now()
        let end = start.addingTimeInterval(TimeInterval(state.totalSeconds))
        return "\(Self.liveClockFormatter.string(from: start)) → \(Self.liveClockFormatter.string(from: end))"
    }

    public var canDecreaseTime: Bool {
        state.phase != .completed && state.remainingSeconds > FocusTimerEngine.minTotalSeconds
    }

    public var canIncreaseTime: Bool {
        state.phase != .completed && state.remainingSeconds < FocusTimerEngine.maxTotalSeconds
    }

    public var isSoundscapeActive: Bool {
        state.phase == .running && state.soundscape != .silence
    }

    public func configure(for task: NebliiTask) {
        stopLoopAndAudio()
        state = Self.makeTaskState(for: task, soundscape: state.soundscape)
        linkedTask = task
        taskTimeRangeText = Self.formattedTimeRange(startTime: task.startTime, endTime: task.endTime)
        resetSessionTracking()
        persistSnapshot()
    }

    public func configureQuickSession(
        title: String,
        emoji: String,
        minutes: Int,
        badgeColor: NebliiBadgeColor = .cream
    ) {
        stopLoopAndAudio()
        let seconds = FocusTimerEngine.clampedSeconds(forMinutes: minutes)
        state = FocusTimerState(
            taskID: nil,
            taskTitle: title,
            taskEmoji: emoji,
            badgeColor: badgeColor,
            totalSeconds: seconds,
            remainingSeconds: seconds,
            elapsedSeconds: 0,
            phase: .idle,
            soundscape: state.soundscape
        )
        linkedTask = nil
        taskTimeRangeText = nil
        resetSessionTracking()
        persistSnapshot()
    }

    public func togglePlayPause() {
        switch state.phase {
        case .idle, .paused:
            if sessionStartedAt == nil {
                sessionStartedAt = now()
            }
            state = FocusTimerEngine.start(state)
            targetEndDate = now().addingTimeInterval(TimeInterval(state.remainingSeconds))
            if autoplayMusic {
                soundscapeService.start(soundscape: state.soundscape)
            }
            startTimerLoop()
            persistSnapshot()
            NebliiHaptics.mediumImpact()
        case .running:
            state = FocusTimerEngine.pause(state)
            stopLoopAndAudio()
            persistSnapshot()
            NebliiHaptics.lightImpact()
        case .completed:
            break
        }
    }

    public func adjustTime(minutes: Int) {
        state = FocusTimerEngine.adjustMinutes(state, deltaMinutes: minutes)
        if state.phase == .running {
            targetEndDate = now().addingTimeInterval(TimeInterval(state.remainingSeconds))
        }
        persistSnapshot()
    }

    public func selectSoundscape(_ soundscape: SoundscapeKind) {
        var updated = state
        updated.soundscape = soundscape
        state = updated
        if state.phase == .running {
            soundscapeService.start(soundscape: soundscape)
        }
        persistSnapshot()
    }

    public func reset() {
        stopLoopAndAudio()
        state = FocusTimerEngine.reset(state)
        resetSessionTracking()
        persistSnapshot()
    }

    public func tickOnce() {
        applyTick(seconds: 1)
    }

    /// Reconciles countdown against wall-clock `now()` so background suspension never stalls the timer.
    public func reconcileElapsedTime() {
        guard state.phase == .running, let targetEndDate else { return }
        let expectedRemaining = max(0, Int(ceil(targetEndDate.timeIntervalSince(now()))))
        let delta = state.remainingSeconds - expectedRemaining
        if delta > 0 {
            applyTick(seconds: delta)
        }
    }

    private func applyTick(seconds: Int) {
        let step = max(1, seconds)
        state = FocusTimerEngine.tick(state, seconds: step)
        if state.phase == .completed {
            stopLoopAndAudio()
            presentCompletionSummary()
            persistSnapshot()
            NebliiHaptics.success()
        } else if state.elapsedSeconds % Self.snapshotPersistIntervalSeconds == 0 || step > 1 {
            persistSnapshot()
        }
    }

    public func completeEarly() {
        stopLoopAndAudio()
        state = FocusTimerEngine.completeEarly(state)
        presentCompletionSummary()
        persistSnapshot()
        NebliiHaptics.success()
    }

    @discardableResult
    public func finishSession(in context: ModelContext, markTaskComplete: Bool) -> FocusSessionRecord {
        stopLoopAndAudio()
        if state.phase != .completed {
            state = FocusTimerEngine.completeEarly(state)
        }

        let completionDate = now()
        let startedAt = sessionStartedAt
            ?? completionDate.addingTimeInterval(-TimeInterval(state.elapsedSeconds))

        let record = FocusSessionRecord(
            taskID: state.taskID,
            taskTitle: state.taskTitle,
            taskEmoji: state.taskEmoji,
            plannedMinutes: state.plannedMinutes,
            elapsedSeconds: state.elapsedSeconds,
            soundscape: state.soundscape,
            startedAt: startedAt,
            completedAt: completionDate,
            didComplete: true
        )
        context.insert(record)

        if let task = resolveTask(in: context) {
            task.recordActualDuration(elapsedSeconds: state.elapsedSeconds)
            if markTaskComplete, !task.isCompleted {
                task.toggleCompleted(at: completionDate)
            }
        }

        do {
            try context.save()
            persistenceErrorMessage = nil
        } catch {
            NebliiLog.error(category: "FocusTimerViewModel", "Failed saving focus session: \(error.localizedDescription)")
            persistenceErrorMessage = error.localizedDescription
        }

        lastCompletedRecord = record
        presentCompletionSummary()
        persistSnapshot()
        return record
    }

    public func makeActivitySnapshot() -> FocusActivitySnapshot {
        FocusActivitySnapshot(
            taskID: state.taskID,
            taskTitle: state.taskTitle,
            taskEmoji: state.taskEmoji,
            totalSeconds: state.totalSeconds,
            remainingSeconds: state.remainingSeconds,
            isRunning: state.phase == .running,
            soundscape: state.soundscape,
            updatedAt: now()
        )
    }
}

private extension FocusTimerViewModel {
    func startTimerLoop() {
        let interval = tickNanoseconds
        let loopTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: interval)
                } catch {
                    break
                }
                guard !Task.isCancelled, let self else { break }
                let beforeRemaining = self.state.remainingSeconds
                self.reconcileElapsedTime()
                if self.state.phase == .running, self.state.remainingSeconds == beforeRemaining {
                    self.tickOnce()
                }
                if self.state.phase != .running { break }
            }
        }
        loopBox.replace(with: loopTask)
    }

    func stopLoopAndAudio() {
        targetEndDate = nil
        loopBox.replace(with: nil)
        soundscapeService.stop()
    }

    func resetSessionTracking() {
        sessionStartedAt = nil
        lastCompletedRecord = nil
        isShowingCompletionSummary = false
    }

    func presentCompletionSummary() {
        isSoundscapePickerPresented = false
        isPresetPickerPresented = false
        isCustomDurationPresented = false
        isAlarmSheetPresented = false
        isShowingCompletionSummary = true
    }

    func persistSnapshot() {
        sharedDefaults.saveFocusSnapshot(makeActivitySnapshot())
    }

    func resolveTask(in context: ModelContext) -> NebliiTask? {
        if let linkedTask { return linkedTask }
        guard let targetID = state.taskID else { return nil }
        var descriptor = FetchDescriptor<NebliiTask>(
            predicate: #Predicate { task in task.id == targetID }
        )
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            NebliiLog.error(category: "FocusTimerViewModel", "Failed resolving linked focus task: \(error.localizedDescription)")
            return nil
        }
    }

    static func makeTaskState(for task: NebliiTask, soundscape: SoundscapeKind) -> FocusTimerState {
        let seconds = FocusTimerEngine.clampedSeconds(forMinutes: task.durationMinutes)
        return FocusTimerState(
            taskID: task.id,
            taskTitle: task.title,
            taskEmoji: task.emoji,
            badgeColor: task.badgeColor,
            totalSeconds: seconds,
            remainingSeconds: seconds,
            elapsedSeconds: 0,
            phase: .idle,
            soundscape: soundscape
        )
    }

    static func formattedTimeRange(startTime: Date?, endTime: Date?) -> String? {
        guard let startTime, let endTime else { return nil }
        let formatter = Self.timeRangeFormatter
        return "\(formatter.string(from: startTime)) → \(formatter.string(from: endTime))"
    }
}
