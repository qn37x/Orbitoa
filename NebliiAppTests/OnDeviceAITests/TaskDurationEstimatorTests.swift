import Foundation
import SwiftData
import Testing

@testable import NebliiApp

@Suite("Hybrid Task Duration Estimator")
struct TaskDurationEstimatorTests {
    @Test("Weighted median estimates similar recurring tasks accurately and rejects outliers")
    func similarHistoryWeightedMedian() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let listID = UUID()
        let tasks = [
            NebliiTask(
                title: "Refactor SwiftUI list view",
                durationMinutes: 30,
                actualDurationMinutes: 45,
                isCompleted: true,
                completedAt: now.addingTimeInterval(-86_400),
                listID: listID,
                categoryName: "Engineering"
            ),
            NebliiTask(
                title: "Refactor SwiftUI settings sheet",
                durationMinutes: 30,
                actualDurationMinutes: 50,
                isCompleted: true,
                completedAt: now.addingTimeInterval(-172_800),
                listID: listID,
                categoryName: "Engineering"
            ),
            NebliiTask(
                title: "Refactor SwiftUI mood card",
                durationMinutes: 30,
                actualDurationMinutes: 40,
                isCompleted: true,
                completedAt: now.addingTimeInterval(-259_200),
                listID: listID,
                categoryName: "Engineering"
            ),
            // Forgotten timer outlier (500m on a 30m task) must be excluded.
            NebliiTask(
                title: "Refactor SwiftUI header",
                durationMinutes: 30,
                actualDurationMinutes: 500,
                isCompleted: true,
                completedAt: now,
                listID: listID,
                categoryName: "Engineering"
            )
        ]

        let estimate = TaskDurationEstimator.estimate(
            forTitle: "Refactor SwiftUI planner row",
            listID: listID,
            categoryName: "Engineering",
            baseEstimateMinutes: 30,
            from: tasks,
            referenceDate: now
        )

        #expect(estimate != nil)
        #expect(estimate?.source == .similarHistory)
        #expect(estimate?.matchedSampleCount == 3)
        #expect(estimate?.suggestedMinutes == 45)
    }

    @Test("Cold-start tasks fall back to personal category pace calibration")
    func coldStartCategoryCalibration() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let samples = [
            TaskDurationSample(
                title: "Write release notes",
                estimatedMinutes: 20,
                actualMinutes: 30,
                categoryName: "Marketing",
                completedAt: now.addingTimeInterval(-86_400)
            ),
            TaskDurationSample(
                title: "Design launch banner",
                estimatedMinutes: 40,
                actualMinutes: 60,
                categoryName: "Marketing",
                completedAt: now.addingTimeInterval(-172_800)
            ),
            TaskDurationSample(
                title: "Record demo clip",
                estimatedMinutes: 30,
                actualMinutes: 45,
                categoryName: "Marketing",
                completedAt: now.addingTimeInterval(-259_200)
            )
        ]

        let estimate = TaskDurationEstimator.estimate(
            forTitle: "Host community AMA session",
            categoryName: "Marketing",
            baseEstimateMinutes: 30,
            samples: samples,
            referenceDate: now
        )

        #expect(estimate != nil)
        #expect(estimate?.source == .categoryCalibration)
        #expect(estimate?.suggestedMinutes == 45)
        #expect(abs((estimate?.calibrationMultiplier ?? 0) - 1.5) < 0.05)
    }

    @Test("Prompt context block formats compact few-shot examples for MLX")
    func promptContextBlockFormatting() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let samples = [
            TaskDurationSample(title: "Audit MLX memory usage", estimatedMinutes: 30, actualMinutes: 50, completedAt: now),
            TaskDurationSample(title: "Audit MLX cache limits", estimatedMinutes: 25, actualMinutes: 40, completedAt: now),
            TaskDurationSample(title: "Audit MLX image scaling", estimatedMinutes: 30, actualMinutes: 45, completedAt: now)
        ]

        let block = TaskDurationEstimator.promptContextBlock(
            for: "Audit MLX inference latency",
            samples: samples,
            referenceDate: now
        )
        #expect(block?.contains("[USER DURATION HISTORY]") == true)
        #expect(block?.contains("Statistical anchor: ~45m") == true)
    }

    @Test("FocusTimerViewModel records accumulated actualDurationMinutes on linked task")
    @MainActor
    func focusSessionRecordsActualDuration() throws {
        let container = try NebliiModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let task = NebliiTask(title: "Deep coding block", durationMinutes: 30)
        context.insert(task)
        try context.save()

        let initialState = FocusTimerState(
            taskID: task.id,
            taskTitle: task.title,
            taskEmoji: task.emoji,
            badgeColor: task.badgeColor,
            totalSeconds: 1_800,
            remainingSeconds: 600,
            elapsedSeconds: 1_200,
            phase: .running,
            soundscape: .silence
        )
        let viewModel = FocusTimerViewModel(initialState: initialState, initialTask: task)
        _ = viewModel.finishSession(in: context, markTaskComplete: false)
        #expect(task.actualDurationMinutes == 20)

        task.recordActualDuration(elapsedSeconds: 900)
        #expect(task.actualDurationMinutes == 35)
    }
}
