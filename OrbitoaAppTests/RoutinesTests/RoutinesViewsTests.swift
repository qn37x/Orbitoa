import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import OrbitoaApp

final class RoutinesViewsTests: XCTestCase {
    @MainActor
    func testRoutineEditorDraftFromRoutineSortsStepsAndSanitizesWeekdays() {
        let stepLate = RoutineStep(title: "Step B", emoji: "📝", durationMinutes: 10, sortOrder: 1)
        let stepEarly = RoutineStep(title: "Step A", emoji: "💧", durationMinutes: 5, sortOrder: 0)
        let routine = RoutineTemplate(
            title: "Morning Anchor",
            summary: "Gentle flow",
            emoji: "🌅",
            badgeColor: .peach,
            section: .morning,
            isBuiltIn: true,
            isActive: true,
            weekdays: [6, 2, 0, 2, 9],
            steps: [stepLate, stepEarly]
        )

        let draft = RoutineEditorDraft(routine: routine)
        XCTAssertEqual(draft.title, "Morning Anchor")
        XCTAssertEqual(draft.summary, "Gentle flow")
        XCTAssertEqual(draft.emoji, "🌅")
        XCTAssertEqual(draft.badgeColor, .peach)
        XCTAssertEqual(draft.section, .morning)
        XCTAssertTrue(draft.isActive)
        XCTAssertEqual(draft.weekdays, [2, 6])
        XCTAssertEqual(draft.steps.map(\.title), ["Step A", "Step B"])
        XCTAssertEqual(draft.totalDurationMinutes, 15)
    }

    @MainActor
    func testViewModelFilteringDelegationMatchesSectionQueryAndActiveOnly() {
        let morningActive = RoutineTemplate(title: "Morning Walk", section: .morning, isActive: true)
        let morningPaused = RoutineTemplate(title: "Morning Prep", section: .morning, isActive: false)
        let eveningActive = RoutineTemplate(title: "Evening Reading", section: .evening, isActive: true)
        let all = [morningActive, morningPaused, eveningActive]

        let viewModel = RoutinesViewModel(
            selectedSectionFilter: .morning,
            searchQuery: "morning",
            showActiveOnly: true
        )

        let filtered = viewModel.filteredRoutines(from: all)
        XCTAssertEqual(filtered.map(\.title), ["Morning Walk"])

        let blueprints = viewModel.filteredBlueprints()
        XCTAssertTrue(blueprints.allSatisfy { $0.section == .morning })
        XCTAssertFalse(blueprints.isEmpty)
    }

    @MainActor
    func testLeafViewsInstantiateCleanlyAndHonorCallbacks() throws {
        let routine = RoutineTemplate(
            title: "Study Sprint",
            summary: "Focused study block",
            emoji: "📚",
            badgeColor: .sky,
            section: .day,
            isBuiltIn: false,
            isActive: true,
            weekdays: [2, 3, 4, 5, 6],
            steps: [
                RoutineStep(title: "Gather notes", emoji: "📝", durationMinutes: 5, sortOrder: 0),
                RoutineStep(title: "Focus block", emoji: "🧠", durationMinutes: 25, sortOrder: 1)
            ]
        )
        let viewModel = RoutinesViewModel()

        let standaloneCard = RoutineCardView(routine: routine, onToggleActive: {})
        let navLinkCard = RoutineCardView(
            routine: routine,
            viewModel: viewModel,
            onSelectRoutine: nil,
            onToggleActive: {}
        )
        let callbackCard = RoutineCardView(
            routine: routine,
            viewModel: viewModel,
            onSelectRoutine: { _ in },
            onToggleActive: {}
        )
        _ = standaloneCard.body
        _ = navLinkCard.body
        _ = callbackCard.body

        let blueprint = try XCTUnwrap(RoutinesCatalogEngine.builtInBlueprints.first)
        let blueprintCard = RoutineBlueprintCardView(
            blueprint: blueprint,
            isAdopted: true,
            onAdopt: {}
        )
        _ = blueprintCard.body

        _ = RoutineEditorView().body
        _ = RoutineEditorView(existingRoutine: routine, viewModel: viewModel).body

        let stepRow = RoutineStepRowView(
            stepNumber: 1,
            emoji: "📝",
            title: "Gather notes",
            durationMinutes: 5,
            badgeColor: .sky,
            scheduledTimeRange: "12.00 PM → 12.05 PM",
            isLast: false
        )
        _ = stepRow.body

        var stepDraft = RoutineStepDraft(title: "Gather notes", emoji: "📝", durationMinutes: 5)
        let stepBinding = Binding(get: { stepDraft }, set: { stepDraft = $0 })
        let stepEditorRow = RoutineStepEditorRowView(
            step: stepBinding,
            stepNumber: 1,
            badgeColor: .sky,
            canMoveUp: false,
            canMoveDown: true,
            canDelete: true,
            onMoveUp: {},
            onMoveDown: {},
            onDelete: {}
        )
        _ = stepEditorRow.body
    }

    @MainActor
    func testQueryBackedViewsHostInContainerAndHonorOptionalCallbacks() throws {
        let routine = RoutineTemplate(
            title: "Study Sprint",
            summary: "Focused study block",
            emoji: "📚",
            badgeColor: .sky,
            section: .day,
            isBuiltIn: false,
            isActive: true,
            weekdays: [2, 3, 4, 5, 6]
        )
        let viewModel = RoutinesViewModel()
        viewModel.statusMessage = "Updated"

        let defaultLibrary = RoutinesLibraryView()
        XCTAssertNil(defaultLibrary.onSelectRoutine)

        let injectedLibrary = RoutinesLibraryView(viewModel: viewModel, onSelectRoutine: nil)
        XCTAssertNil(injectedLibrary.onSelectRoutine)

        var selectedRoutineID: UUID?
        let callbackLibrary = RoutinesLibraryView(viewModel: viewModel) { selectedRoutineID = $0 }
        XCTAssertNotNil(callbackLibrary.onSelectRoutine)
        callbackLibrary.onSelectRoutine?(routine.id)
        XCTAssertEqual(selectedRoutineID, routine.id)

        #if canImport(UIKit)
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        container.mainContext.insert(routine)
        let emptyRoutine = RoutineTemplate(title: "Empty", section: .anytime, steps: [])
        container.mainContext.insert(emptyRoutine)
        try container.mainContext.save()

        hostAndLayout(NavigationStack { defaultLibrary }, container: container)
        hostAndLayout(NavigationStack { injectedLibrary }, container: container)
        hostAndLayout(callbackLibrary, container: container)
        hostAndLayout(RoutineDetailView(routine: routine, viewModel: viewModel), container: container)
        hostAndLayout(RoutineDetailView(routine: emptyRoutine, viewModel: viewModel), container: container)
        hostAndLayout(RoutineDetailView(routineID: routine.id, viewModel: viewModel), container: container)
        hostAndLayout(RoutineDetailView(routineID: UUID(), viewModel: viewModel), container: container)
        hostAndLayout(RoutineDetailByIDView(routineID: routine.id, viewModel: viewModel), container: container)
        #endif
    }

    @MainActor
    func testRoutineEditorDraftDefaultsPreservesIDsAndClampsDuration() {
        let defaultDraft = RoutineEditorDraft()
        XCTAssertEqual(defaultDraft.title, "")
        XCTAssertEqual(defaultDraft.summary, "")
        XCTAssertEqual(defaultDraft.emoji, "✨")
        XCTAssertEqual(defaultDraft.badgeColor, .lavender)
        XCTAssertEqual(defaultDraft.section, .morning)
        XCTAssertTrue(defaultDraft.isActive)
        XCTAssertEqual(defaultDraft.weekdays, [2, 3, 4, 5, 6])
        XCTAssertEqual(defaultDraft.steps.count, 1)
        XCTAssertEqual(defaultDraft.steps.first?.title, "First step")
        XCTAssertEqual(defaultDraft.steps.first?.durationMinutes, 5)
        XCTAssertEqual(defaultDraft.totalDurationMinutes, 5)

        let firstStep = RoutineStep(title: "Water", emoji: "💧", durationMinutes: 5, sortOrder: 0)
        firstStep.durationMinutes = 0
        let secondStep = RoutineStep(title: "Walk", emoji: "🏃", durationMinutes: 10, sortOrder: 1)
        let routine = RoutineTemplate(
            title: "Morning Flow",
            steps: [secondStep, firstStep]
        )

        let draft = RoutineEditorDraft(routine: routine)
        XCTAssertEqual(draft.steps.map(\.id), [firstStep.id, secondStep.id])
        XCTAssertEqual(draft.steps.map(\.durationMinutes), [1, 10])
        XCTAssertEqual(draft.totalDurationMinutes, 11)
    }

    @MainActor
    func testLeafViewBoundaryConfigurationsInstantiateCleanly() throws {
        let zeroRow = RoutineStepRowView(
            stepNumber: 1,
            emoji: "💧",
            title: "Hydrate",
            durationMinutes: 0,
            badgeColor: .mint,
            scheduledTimeRange: nil,
            isLast: true
        )
        XCTAssertEqual(zeroRow.durationMinutes, 1)
        _ = zeroRow.body

        let negativeRow = RoutineStepRowView(
            stepNumber: 2,
            emoji: "🧘",
            title: "Breathe",
            durationMinutes: -5,
            badgeColor: .peach,
            scheduledTimeRange: nil,
            isLast: false
        )
        XCTAssertEqual(negativeRow.durationMinutes, 1)
        _ = negativeRow.body

        let builtInPaused = RoutineTemplate(
            title: "Paused Built-In",
            summary: "   ",
            isBuiltIn: true,
            isActive: false,
            weekdays: [],
            steps: [RoutineStep(title: "One step", durationMinutes: 5)]
        )
        _ = RoutineCardView(routine: builtInPaused, onToggleActive: {}).body

        let blueprint = try XCTUnwrap(RoutinesCatalogEngine.builtInBlueprints.last)
        _ = RoutineBlueprintCardView(blueprint: blueprint, isAdopted: false, onAdopt: {}).body

        var stepDraft = RoutineStepDraft(title: "Final step", durationMinutes: 1)
        let stepBinding = Binding(get: { stepDraft }, set: { stepDraft = $0 })
        _ = RoutineStepEditorRowView(
            step: stepBinding,
            stepNumber: 2,
            badgeColor: .butter,
            canMoveUp: true,
            canMoveDown: false,
            canDelete: false,
            onMoveUp: {},
            onMoveDown: {},
            onDelete: {}
        ).body
    }

    #if canImport(UIKit)
    @MainActor
    private func hostAndLayout<V: View>(_ view: V, container: ModelContainer) {
        let controller = UIHostingController(rootView: view.modelContainer(container))
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.view.layoutIfNeeded()
        XCTAssertNotNil(controller.view)
    }
    #endif
}
