import Foundation
import Observation
#if canImport(os)
import os
#endif
import SwiftData

private enum FocusTimerLog {
    #if canImport(os)
    private static let logger = Logger(subsystem: "com.orbitoa.app", category: "FocusTimerViewModel")
    #endif
    static func error(_ message: String) {
        #if canImport(os)
        logger.error("\(message)")
        #endif
    }
}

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
    public private(set) var didNewlyUnlockDeepDiver = false
    public private(set) var taskTimeRangeText: String?
    public private(set) var linkedTask: OrbitoaTask?
    public private(set) var persistenceErrorMessage: String?

    public var markTaskCompleteOnFinish = true
    public var isSoundscapePickerPresented = false
    public var isPresetPickerPresented = false
    public var isShowingCompletionSummary = false

    private let soundscapeService: any FocusSoundscapePlaying
    private let sharedDefaults: OrbitoaSharedDefaults
    private let tickNanoseconds: UInt64
    private let now: () -> Date
    private let loopBox = FocusTimerLoopBox()

    public init(
        initialState: FocusTimerState? = nil,
        initialTask: OrbitoaTask? = nil,
        soundscapeService: any FocusSoundscapePlaying = FocusSoundscapeService(),
        sharedDefaults: OrbitoaSharedDefaults = OrbitoaSharedDefaults(),
        tickNanoseconds: UInt64 = 1_000_000_000,
        now: @escaping () -> Date = { Date() }
    ) {
        if let initialState {
            self.state = initialState
            self.linkedTask = initialTask
            self.taskTimeRangeText = initialTask.flatMap {
                Self.formattedTimeRange(startTime: $0.startTime, endTime: $0.endTime)
            }
        } else if let initialTask {
            self.state = Self.makeTaskState(for: initialTask, soundscape: .lofiBeats)
            self.linkedTask = initialTask
            self.taskTimeRangeText = Self.formattedTimeRange(
                startTime: initialTask.startTime,
                endTime: initialTask.endTime
            )
        } else {
            self.state = FocusTimerState(
                taskTitle: "Laundry",
                taskEmoji: "🧺",
                badgeColor: .cream,
                totalSeconds: 1_800,
                soundscape: .lofiBeats
            )
            self.linkedTask = nil
            self.taskTimeRangeText = nil
        }
        self.displayPhase = self.state.phase
        self.displaySoundscape = self.state.soundscape
        self.displayTaskTitle = self.state.taskTitle
        self.displayPlannedMinutes = self.state.plannedMinutes
        self.displayTaskID = self.state.taskID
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

    /// Indicates whether `-5` minute adjustment is currently available.
    public var canDecreaseTime: Bool {
        state.phase != .completed && state.remainingSeconds > FocusTimerEngine.minTotalSeconds
    }

    /// Indicates whether `+5` minute adjustment is currently available.
    public var canIncreaseTime: Bool {
        state.phase != .completed && state.remainingSeconds < FocusTimerEngine.maxTotalSeconds
    }

    /// Indicates whether ambient soundscape bars should animate.
    public var isSoundscapeActive: Bool {
        state.phase == .running && state.soundscape != .silence
    }

    /// Configures the focus timer for a specific `OrbitoaTask`.
    public func configure(for task: OrbitoaTask) {
        stopLoopAndAudio()
        state = Self.makeTaskState(for: task, soundscape: state.soundscape)
        linkedTask = task
        taskTimeRangeText = Self.formattedTimeRange(startTime: task.startTime, endTime: task.endTime)
        resetSessionTracking()
        persistSnapshot()
    }

    /// Configures a standalone quick-focus session using a preset minute duration.
    public func configureQuickSession(
        title: String,
        emoji: String,
        minutes: Int,
        badgeColor: OrbitoaBadgeColor = .cream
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

    /// Starts, pauses, or resumes the active countdown and synchronized ambient soundscape.
    public func togglePlayPause() {
        switch state.phase {
        case .idle, .paused:
            if sessionStartedAt == nil {
                sessionStartedAt = now()
            }
            state = FocusTimerEngine.start(state)
            soundscapeService.start(soundscape: state.soundscape)
            startTimerLoop()
            persistSnapshot()
        case .running:
            state = FocusTimerEngine.pause(state)
            stopLoopAndAudio()
            persistSnapshot()
        case .completed:
            break
        }
    }

    /// Adjusts remaining and total session time by `minutes`, clamped within `[60, 10800]` seconds.
    public func adjustTime(minutes: Int) {
        state = FocusTimerEngine.adjustMinutes(state, deltaMinutes: minutes)
        persistSnapshot()
    }

    /// Selects a new ambient soundscape and applies it immediately if the timer is running.
    public func selectSoundscape(_ soundscape: SoundscapeKind) {
        var updated = state
        updated.soundscape = soundscape
        state = updated
        if state.phase == .running {
            soundscapeService.start(soundscape: soundscape)
        }
        persistSnapshot()
    }

    /// Resets the current timer back to `.idle` with full planned duration.
    public func reset() {
        stopLoopAndAudio()
        state = FocusTimerEngine.reset(state)
        resetSessionTracking()
        persistSnapshot()
    }

    /// Advances the countdown by 1 second, throttling snapshot writes to phase edges and 15s intervals.
    public func tickOnce() {
        state = FocusTimerEngine.tick(state, seconds: 1)
        if state.phase == .completed {
            stopLoopAndAudio()
            presentCompletionSummary()
            persistSnapshot()
        } else if state.elapsedSeconds % Self.snapshotPersistIntervalSeconds == 0 {
            persistSnapshot()
        }
    }

    /// Ends the active session early and transitions to `.completed` without discarding elapsed seconds.
    public func completeEarly() {
        stopLoopAndAudio()
        state = FocusTimerEngine.completeEarly(state)
        presentCompletionSummary()
        persistSnapshot()
    }

    /// Persists a completed `FocusSessionRecord`, optionally marks the linked task done, and updates trophies.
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

        if markTaskComplete, let task = resolveTask(in: context), !task.isCompleted {
            task.toggleCompleted(at: completionDate)
        }

        didNewlyUnlockDeepDiver = incrementDeepDiverTrophy(in: context, at: completionDate)
        do {
            try context.save()
            persistenceErrorMessage = nil
        } catch {
            FocusTimerLog.error("Failed saving focus session: \(error.localizedDescription)")
            persistenceErrorMessage = error.localizedDescription
        }

        lastCompletedRecord = record
        presentCompletionSummary()
        persistSnapshot()
        return record
    }

    /// Builds a lightweight `FocusActivitySnapshot` for widgets and Live Activities.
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
                guard !Task.isCancelled, let self else {
                    break
                }
                self.tickOnce()
                if self.state.phase != .running {
                    break
                }
            }
        }
        loopBox.replace(with: loopTask)
    }

    func stopLoopAndAudio() {
        loopBox.replace(with: nil)
        soundscapeService.stop()
    }

    func resetSessionTracking() {
        sessionStartedAt = nil
        lastCompletedRecord = nil
        didNewlyUnlockDeepDiver = false
        isShowingCompletionSummary = false
    }

    func presentCompletionSummary() {
        isSoundscapePickerPresented = false
        isPresetPickerPresented = false
        isShowingCompletionSummary = true
    }

    func persistSnapshot() {
        sharedDefaults.saveFocusSnapshot(makeActivitySnapshot())
    }

    func resolveTask(in context: ModelContext) -> OrbitoaTask? {
        if let linkedTask {
            return linkedTask
        }
        guard let targetID = state.taskID else {
            return nil
        }
        var descriptor = FetchDescriptor<OrbitoaTask>(
            predicate: #Predicate { task in
                task.id == targetID
            }
        )
        descriptor.fetchLimit = 1
        do {
            return try context.fetch(descriptor).first
        } catch {
            FocusTimerLog.error("Failed resolving linked focus task: \(error.localizedDescription)")
            return nil
        }
    }

    func incrementDeepDiverTrophy(in context: ModelContext, at date: Date) -> Bool {
        var descriptor = FetchDescriptor<TrophyRecord>()
        descriptor.fetchLimit = 20
        let trophies: [TrophyRecord]
        do {
            trophies = try context.fetch(descriptor)
        } catch {
            FocusTimerLog.error("Failed fetching trophies in focus timer: \(error.localizedDescription)")
            return false
        }
        guard let deepDiver = trophies.first(where: { $0.kind == .deepDiver }) else {
            return false
        }
        return deepDiver.incrementProgress(by: 1, at: date)
    }

    static func makeTaskState(for task: OrbitoaTask, soundscape: SoundscapeKind) -> FocusTimerState {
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
        guard let startTime, let endTime else {
            return nil
        }
        let formatter = Self.timeRangeFormatter
        return "\(formatter.string(from: startTime)) → \(formatter.string(from: endTime))"
    }
}