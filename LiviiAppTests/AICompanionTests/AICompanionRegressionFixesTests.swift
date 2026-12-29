import Foundation
import SwiftData
import XCTest

@testable import LiviiApp

private final class SendableViewModelRef: @unchecked Sendable {
    @MainActor var viewModel: AICompanionViewModel?
}

private struct StreamingPartialVoiceClient: TaskVoiceCaptureClient {
    let partials: [String]
    let finalTranscript: String
    let onAfterFirstPartial: (@Sendable () async -> Void)?

    func requestAuthorization() async -> Bool { true }
    func captureSampleTranscript() async throws -> String { finalTranscript }

    func streamLiveTranscript(
        localeIdentifier: String?,
        onPartialTranscript: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        _ = localeIdentifier
        for (index, partial) in partials.enumerated() {
            onPartialTranscript(partial)
            try? await Task.sleep(nanoseconds: 20_000_000)
            if index == 0, let onAfterFirstPartial {
                await onAfterFirstPartial()
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
        }
        return finalTranscript
    }
}

final class AICompanionRegressionFixesTests: XCTestCase {
    func testExtractorParsesSpanishStepsAndStandaloneBullets() {
        let spanishReply = """
        Claro, aquí tienes tus tareas:
        - Comprar leche y pan en el súper
        - Enviar propuesta al cliente antes de las 5
        """
        let plan = LiviiActionPlanTextExtractor.extractPlanIfStructured(
            from: spanishReply,
            userRequestText: "Ayúdame a organizar mis tareas de hoy"
        )
        XCTAssertNotNil(plan)
        XCTAssertEqual(plan?.planTitle, "Plan de acción")
        XCTAssertEqual(plan?.tasks.count, 2)
        XCTAssertEqual(plan?.tasks.first?.title, "Comprar leche y pan en el súper")
    }

    func testExtractorParsesSingleTaskWhenUserExplicitlyRequestsTask() {
        let singleReply = "- Revisar presentación del proyecto mañana"
        let plan = LiviiActionPlanTextExtractor.extractPlanIfStructured(
            from: singleReply,
            userRequestText: "Agrega una tarea para revisar presentación del proyecto"
        )
        XCTAssertNotNil(plan)
        XCTAssertEqual(plan?.tasks.count, 1)
    }

    @MainActor
    func testApplyMultimodalResponseShowsAcceptedCardsForCreatedTasks() {
        let vm = AICompanionViewModel(
            sharedDefaults: LiviiSharedDefaults(suiteName: "group.livii.cards.\(UUID().uuidString)")
        )
        let created = LiviiCreatedTaskResult(
            taskID: UUID().uuidString,
            title: "Comprar café",
            emoji: "☕️",
            badgeColorHex: "#FFF8E7",
            durationMinutes: 20,
            scheduledStartISO: nil,
            sectionRaw: "anytime",
            subtaskCount: 0
        )
        let response = LiviiInferenceResponse(
            replyText: "Agregué tu tarea.",
            createdTasks: [created]
        )
        vm.applyMultimodalResponse(response, referenceDate: Date())

        let lastMessage = vm.messages.last
        XCTAssertEqual(lastMessage?.proposals.count, 1)
        XCTAssertEqual(lastMessage?.proposals.first?.title, "Comprar café")
        XCTAssertEqual(lastMessage?.proposals.first?.isAccepted, true)
    }

    @MainActor
    func testManualTypingDuringLiveVoiceDictationIsPreserved() async {
        let defaults = LiviiSharedDefaults(suiteName: "group.livii.voicetype.\(UUID().uuidString)")
        let ref = SendableViewModelRef()
        let client = StreamingPartialVoiceClient(
            partials: ["comprar leche", "comprar leche y huevos"],
            finalTranscript: "comprar leche y huevos",
            onAfterFirstPartial: {
                await MainActor.run {
                    ref.viewModel?.draftText += " orgánica"
                }
            }
        )
        let vm = AICompanionViewModel(voiceClient: client, sharedDefaults: defaults)
        ref.viewModel = vm

        await vm.startVoiceCapture()
        XCTAssertTrue(vm.draftText.contains("orgánica"))
        XCTAssertTrue(vm.draftText.contains("y huevos"))
    }
}
