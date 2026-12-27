import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

final class LiviiTaskStoreBridgeTests: XCTestCase {
    func testParseAndFormatISO8601DatesAcrossUTCFractionalAndLocalInputs() throws {
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))

        let utcDate = LiviiBadgeColorMapper.parseISO8601Date(
            "2026-05-12T14:30:00Z",
            calendar: utcCalendar
        )
        XCTAssertNotNil(utcDate)
        XCTAssertEqual(
            LiviiBadgeColorMapper.formatISO8601Date(try XCTUnwrap(utcDate), timeZone: utcCalendar.timeZone),
            "2026-05-12T14:30:00Z"
        )

        let fractionalDate = LiviiBadgeColorMapper.parseISO8601Date(
            "2026-05-12T14:30:00.250Z",
            calendar: utcCalendar
        )
        XCTAssertNotNil(fractionalDate)

        var mexicoCalendar = Calendar(identifier: .gregorian)
        mexicoCalendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: -6 * 3600))
        let localDate = LiviiBadgeColorMapper.parseISO8601Date(
            "2026-05-12T09:15",
            calendar: mexicoCalendar
        )
        let components = mexicoCalendar.dateComponents([.year, .month, .day, .hour, .minute], from: try XCTUnwrap(localDate))
        XCTAssertEqual(components.year, 2026)
        XCTAssertEqual(components.month, 5)
        XCTAssertEqual(components.day, 12)
        XCTAssertEqual(components.hour, 9)
        XCTAssertEqual(components.minute, 15)

        XCTAssertNil(LiviiBadgeColorMapper.parseISO8601Date("   ", calendar: utcCalendar))
        XCTAssertNil(LiviiBadgeColorMapper.parseISO8601Date("not-a-date", calendar: utcCalendar))
        XCTAssertNil(LiviiBadgeColorMapper.parseISO8601Date("2026-02-31T10:00", calendar: utcCalendar))
    }

    func testDecodedToolPayloadsSupportSnakeAndCamelCaseAndRejectMissingFields() throws {
        let snakeJSON = Data(
            """
            {"title":"Deep work","emoji":"🧠","color_hex":"#E8E2FF","duration_minutes":45,
            "scheduled_start_iso":"2026-05-12T10:00:00Z","subtasks":["Outline","Draft"]}
            """.utf8
        )
        let decoded = try JSONDecoder().decode(LiviiDecodedCreateTaskPayload.self, from: snakeJSON)
        XCTAssertEqual(decoded.title, "Deep work")
        XCTAssertEqual(decoded.durationMinutes, 45)
        XCTAssertEqual(decoded.subtasks, ["Outline", "Draft"])

        let subtasksJSON = Data(#"{"task_id":"1234","steps":["Step 1","Step 2"]}"#.utf8)
        let subtasks = try JSONDecoder().decode(LiviiDecodedAddSubtasksPayload.self, from: subtasksJSON)
        XCTAssertEqual(subtasks.taskId, "1234")
        XCTAssertEqual(subtasks.steps.count, 2)

        let malformed = Data(#"{"steps":["Only steps"]}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(LiviiDecodedAddSubtasksPayload.self, from: malformed))
    }

    @MainActor
    func testSwiftDataTaskStoreRejectsEmptyTitleAndPersistsValidTaskWithSubtasks() async throws {
        let container = try LiviiModelContainerFactory.makeContainer(inMemory: true)
        let store = SwiftDataLiviiTaskStore(modelContext: container.mainContext)

        do {
            _ = try await store.createTask(LiviiCreateTaskInput(title: "   "))
            XCTFail("Expected emptyTitle error")
        } catch let error as LiviiTaskToolError {
            XCTAssertEqual(error, .emptyTitle)
        }

        let created = try await store.createTask(
            LiviiCreateTaskInput(
                title: "Clean kitchen",
                emoji: "🧹",
                durationMinutes: 25,
                subtasks: ["Wash dishes", "Wipe counters"]
            )
        )
        XCTAssertEqual(created.title, "Clean kitchen")
        XCTAssertEqual(created.subtaskCount, 2)
        XCTAssertEqual(store.createdTasks.count, 1)
    }

    @MainActor
    func testFocusTimerReconcilesElapsedTimeAfterBackgroundJump() {
        var currentTime = Date(timeIntervalSince1970: 1_700_000_000)
        let viewModel = FocusTimerViewModel(
            initialState: FocusTimerState(
                taskTitle: "Write specs",
                totalSeconds: 600,
                soundscape: .silence
            ),
            now: { currentTime }
        )

        viewModel.togglePlayPause()
        XCTAssertEqual(viewModel.state.phase, .running)

        currentTime = currentTime.addingTimeInterval(180)
        viewModel.reconcileElapsedTime()
        XCTAssertEqual(viewModel.state.remainingSeconds, 420)
        XCTAssertEqual(viewModel.state.elapsedSeconds, 180)
        viewModel.reset()
    }
}
