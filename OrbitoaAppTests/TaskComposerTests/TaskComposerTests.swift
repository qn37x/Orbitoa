import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import OrbitoaApp

final class TaskComposerTests: XCTestCase {
    @MainActor
    func testMockVoiceCaptureClientAuthorizedDeniedAndErrorPaths() async throws {
        let authorizedClient = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "Remind me to do laundry for 45 minutes at 6:30 pm"
        )
        let isAuthorized = await authorizedClient.requestAuthorization()
        XCTAssertTrue(isAuthorized)
        let captured = try await authorizedClient.captureSampleTranscript()
        XCTAssertEqual(captured, "Remind me to do laundry for 45 minutes at 6:30 pm")

        let authorizedVM = TaskComposerViewModel(voiceClient: authorizedClient)
        await authorizedVM.startVoiceCapture()
        XCTAssertEqual(authorizedVM.voiceState, .finished(captured))
        XCTAssertEqual(authorizedVM.title, "Do laundry")
        XCTAssertEqual(authorizedVM.durationMinutes, 45)
        XCTAssertEqual(authorizedVM.section, .evening)
        XCTAssertEqual(authorizedVM.emoji, "🧺")
        XCTAssertEqual(authorizedVM.badgeColor, .sky)
        XCTAssertTrue(authorizedVM.includeStartTime)

        let deniedClient = MockTaskVoiceCaptureClient(isAuthorized: false)
        let isDeniedAuthorized = await deniedClient.requestAuthorization()
        XCTAssertFalse(isDeniedAuthorized)
        do {
            _ = try await deniedClient.captureSampleTranscript()
            XCTFail("Expected notAuthorized error")
        } catch let error as TaskVoiceCaptureError {
            XCTAssertEqual(error, .notAuthorized)
        }

        let deniedVM = TaskComposerViewModel(voiceClient: deniedClient)
        deniedVM.title = "Keep existing title"
        await deniedVM.startVoiceCapture()
        XCTAssertEqual(deniedVM.voiceState, .denied)
        XCTAssertEqual(deniedVM.title, "Keep existing title")

        let errorClient = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "",
            failureMessage: "Microphone busy"
        )
        let errorVM = TaskComposerViewModel(voiceClient: errorClient)
        await errorVM.startVoiceCapture()
        XCTAssertEqual(errorVM.voiceState, .failed("Microphone busy"))

        let blankSpeechClient = MockTaskVoiceCaptureClient(
            isAuthorized: true,
            sampleTranscript: "   "
        )
        let blankSpeechVM = TaskComposerViewModel(voiceClient: blankSpeechClient)
        await blankSpeechVM.startVoiceCapture()
        if case .failed(let message) = blankSpeechVM.voiceState {
            XCTAssertFalse(message.isEmpty)
        } else {
            XCTFail("Expected failed state for blank transcript")
        }
    }

    @MainActor
    func testViewModelSubtaskManagementAndCanSaveValidation() async {
        let viewModel = TaskComposerViewModel(voiceClient: MockTaskVoiceCaptureClient())
        XCTAssertFalse(viewModel.canSave)

        viewModel.title = "   \n "
        XCTAssertFalse(viewModel.canSave)

        viewModel.title = "Clean studio"
        XCTAssertTrue(viewModel.canSave)

        viewModel.generateBreakdownSuggestions()
        XCTAssertFalse(viewModel.isSuggestingBreakdown)
        XCTAssertGreaterThanOrEqual(viewModel.draftSubtasks.count, 3)
        XCTAssertLessThanOrEqual(viewModel.draftSubtasks.count, 5)
        let countAfterFirst = viewModel.draftSubtasks.count

        viewModel.generateBreakdownSuggestions()
        XCTAssertEqual(viewModel.draftSubtasks.count, countAfterFirst)

        viewModel.addCustomSubtask("")
        viewModel.addCustomSubtask("   ")
        XCTAssertEqual(viewModel.draftSubtasks.count, countAfterFirst)

        let missingID = UUID()
        let snapshotBeforeMissing = viewModel.draftSubtasks
        viewModel.toggleDraftSubtask(missingID)
        XCTAssertEqual(viewModel.draftSubtasks, snapshotBeforeMissing)
        viewModel.removeDraftSubtask(missingID)
        XCTAssertEqual(viewModel.draftSubtasks, snapshotBeforeMissing)

        viewModel.addCustomSubtask("  Empty recycling bin  ")
        XCTAssertEqual(viewModel.draftSubtasks.count, countAfterFirst + 1)
        XCTAssertEqual(viewModel.draftSubtasks.last?.title, "Empty recycling bin")
        XCTAssertTrue(viewModel.draftSubtasks.last?.isIncluded ?? false)

        let added = viewModel.draftSubtasks.last
        XCTAssertNotNil(added)
        if let added {
            viewModel.toggleDraftSubtask(added.id)
            XCTAssertFalse(viewModel.draftSubtasks.last?.isIncluded ?? true)

            viewModel.toggleDraftSubtask(added)
            XCTAssertTrue(viewModel.draftSubtasks.last?.isIncluded ?? false)

            viewModel.removeDraftSubtask(added.id)
            XCTAssertEqual(viewModel.draftSubtasks.count, countAfterFirst)
        }
    }

    @MainActor
    func testSaveTaskCreateWithSwiftDataSubtasks() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let list = TaskList(name: "Home", emoji: "🏡", badgeColor: .mint)
        context.insert(list)
        try context.save()

        let createVM = TaskComposerViewModel(
            defaultSection: .morning,
            voiceClient: MockTaskVoiceCaptureClient()
        )
        XCTAssertThrowsError(try createVM.saveTask(in: context)) { error in
            XCTAssertEqual(error as? TaskComposerError, .emptyTitle)
        }

        createVM.title = "  Do laundry  "
        createVM.notes = "Towels and bedding"
        createVM.emoji = "🧺"
        createVM.badgeColor = .sky
        createVM.priority = .high
        createVM.durationMinutes = 45
        createVM.selectedListID = list.id
        createVM.categoryName = "  Home  "
        createVM.includeStartTime = true
        createVM.addCustomSubtask("Load washer")
        createVM.addCustomSubtask("Skip dry clean")
        createVM.addCustomSubtask("Fold towels")
        if let skipped = createVM.draftSubtasks.first(where: { $0.title == "Skip dry clean" }) {
            createVM.toggleDraftSubtask(skipped.id)
        }

        let created = try createVM.saveTask(in: context)
        XCTAssertEqual(created.title, "Do laundry")
        XCTAssertEqual(created.notes, "Towels and bedding")
        XCTAssertEqual(created.emoji, "🧺")
        XCTAssertEqual(created.badgeColor, .sky)
        XCTAssertEqual(created.priority, .high)
        XCTAssertEqual(created.durationMinutes, 45)
        XCTAssertEqual(created.listID, list.id)
        XCTAssertEqual(created.categoryName, "Home")
        XCTAssertNotNil(created.startTime)
        XCTAssertEqual(created.subtasks.count, 2)

        let sortedSubtasks = created.subtasks.sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(sortedSubtasks.map(\.title), ["Load washer", "Fold towels"])
        XCTAssertEqual(sortedSubtasks.map(\.sortOrder), [0, 1])
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaTask>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 2)
    }

    @MainActor
    func testSaveTaskUpdatePreservesCompletionAndCleansOrphans() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext

        let existing = OrbitoaTask(
            title: "Do laundry",
            emoji: "🧺",
            badgeColor: .sky,
            section: .morning,
            durationMinutes: 45
        )
        context.insert(existing)
        let firstSub = SubTask(title: "Load washer", isCompleted: true, sortOrder: 0)
        let secondSub = SubTask(title: "Fold towels", isCompleted: false, sortOrder: 1)
        context.insert(firstSub)
        context.insert(secondSub)
        existing.subtasks.append(firstSub)
        existing.subtasks.append(secondSub)
        try context.save()

        let editVM = TaskComposerViewModel(
            editingTask: existing,
            voiceClient: MockTaskVoiceCaptureClient()
        )
        XCTAssertEqual(editVM.title, "Do laundry")
        XCTAssertEqual(editVM.draftSubtasks.count, 2)

        editVM.title = "Wash & fold laundry"
        editVM.section = .evening
        editVM.includeStartTime = false
        editVM.durationMinutes = 60
        if let second = editVM.draftSubtasks.last {
            editVM.removeDraftSubtask(second.id)
        }
        editVM.addCustomSubtask("Put clothes away")

        let updated = try editVM.saveTask(editing: existing, in: context)
        XCTAssertEqual(updated.id, existing.id)
        XCTAssertEqual(updated.title, "Wash & fold laundry")
        XCTAssertEqual(updated.section, .evening)
        XCTAssertNil(updated.startTime)
        XCTAssertEqual(updated.durationMinutes, 60)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<OrbitoaTask>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SubTask>()), 2)

        let updatedSubtasks = updated.subtasks.sorted { $0.sortOrder < $1.sortOrder }
        XCTAssertEqual(updatedSubtasks.map(\.title), ["Load washer", "Put clothes away"])
        XCTAssertTrue(updatedSubtasks[0].isCompleted)
        XCTAssertFalse(updatedSubtasks[1].isCompleted)
    }

    @MainActor
    func testTaskComposerViewInstantiatesCleanly() async {
        let newView = TaskComposerView(defaultSection: .day, defaultDate: Date()) { _ in }
        let sampleTask = OrbitoaTask(title: "Sample", emoji: "✨", badgeColor: .lavender, section: .morning)
        let editView = TaskComposerView(editingTask: sampleTask)
        let customVM = TaskComposerViewModel(voiceClient: MockTaskVoiceCaptureClient())
        let injectedView = TaskComposerView(viewModel: customVM)

        _ = newView.body
        _ = editView.body
        _ = injectedView.body
        XCTAssertFalse(customVM.canSave)
    }
}
