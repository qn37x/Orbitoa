import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

private enum StorageFailure: Error {
    case unavailable
}

final class OrbitoaModelContainerFactoryTests: XCTestCase {
    @MainActor
    func testMakeContainerUsesAppGroupDirectoryWhenAvailable() async throws {
        let groupRoot = try makeTemporaryDirectory()
        let fallbackRoot = try makeTemporaryDirectory()

        let (container, tier) = try OrbitoaModelContainerFactory.makeContainerWithTier(
            inMemory: false,
            appGroupContainerURLProvider: { _ in groupRoot },
            applicationSupportDirectoryProvider: { fallbackRoot }
        )

        let expectedURL = groupRoot
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent(OrbitoaModelContainerFactory.storeFileName)
        XCTAssertEqual(tier, .appGroup(expectedURL))
        try assertRoundTripTask(in: container.mainContext, title: "AppGroupTask")
        XCTAssertTrue(FileManager.default.fileExists(atPath: expectedURL.deletingLastPathComponent().path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: expectedURL.path))

        let (_, memoryTier) = try OrbitoaModelContainerFactory.makeContainerWithTier(
            inMemory: true,
            appGroupContainerURLProvider: { _ in groupRoot },
            applicationSupportDirectoryProvider: { fallbackRoot }
        )
        XCTAssertEqual(memoryTier, .inMemory)
    }

    @MainActor
    func testMakeContainerFallsBackToLocalSandboxWithoutAppGroupEntitlement() async throws {
        let appSupportRoot = try makeTemporaryDirectory()

        let (container, tier) = try OrbitoaModelContainerFactory.makeContainerWithTier(
            inMemory: false,
            appGroupContainerURLProvider: { _ in nil },
            applicationSupportDirectoryProvider: { appSupportRoot }
        )

        let expectedURL = appSupportRoot
            .appendingPathComponent("Orbitoa", isDirectory: true)
            .appendingPathComponent(OrbitoaModelContainerFactory.storeFileName)
        XCTAssertEqual(tier, .localSandbox(expectedURL))
        try assertRoundTripTask(in: container.mainContext, title: "LocalSandboxTask")
        XCTAssertTrue(FileManager.default.fileExists(atPath: expectedURL.deletingLastPathComponent().path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: expectedURL.path))
    }

    @MainActor
    func testMakeContainerFallsBackToLocalSandboxWhenAppGroupCreationFails() async throws {
        let tempRoot = try makeTemporaryDirectory()
        let blockingFile = tempRoot.appendingPathComponent("not-a-directory")
        XCTAssertTrue(FileManager.default.createFile(atPath: blockingFile.path, contents: Data("x".utf8)))
        let appSupportRoot = try makeTemporaryDirectory()

        let (container, tier) = try OrbitoaModelContainerFactory.makeContainerWithTier(
            inMemory: false,
            appGroupContainerURLProvider: { _ in blockingFile },
            applicationSupportDirectoryProvider: { appSupportRoot }
        )

        let expectedURL = appSupportRoot
            .appendingPathComponent("Orbitoa", isDirectory: true)
            .appendingPathComponent(OrbitoaModelContainerFactory.storeFileName)
        XCTAssertEqual(tier, .localSandbox(expectedURL))
        try assertRoundTripTask(in: container.mainContext, title: "Tier2FallbackTask")
    }

    @MainActor
    func testMakeContainerFallsBackToInMemoryWhenBothPersistentPathsFail() async throws {
        let (container, tier) = try OrbitoaModelContainerFactory.makeContainerWithTier(
            inMemory: false,
            appGroupContainerURLProvider: { _ in nil },
            applicationSupportDirectoryProvider: { throw StorageFailure.unavailable }
        )

        XCTAssertEqual(tier, .inMemory)
        try assertRoundTripTask(in: container.mainContext, title: "InMemoryFallbackTask")
    }

    @MainActor
    func testMakeContainerPersistentDefaultSucceedsWithoutCrashing() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: false)
        let context = container.mainContext
        let markerTitle = "PersistentDefault-\(UUID().uuidString)"
        let task = OrbitoaTask(title: markerTitle)
        context.insert(task)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertTrue(fetched.contains(where: { $0.id == task.id && $0.title == markerTitle }))

        context.delete(task)
        try context.save()
    }

    private func makeTemporaryDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OrbitoaModelContainerFactoryTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: dir)
        }
        return dir
    }

    @MainActor
    private func assertRoundTripTask(in context: ModelContext, title: String) throws {
        let task = OrbitoaTask(title: title)
        context.insert(task)
        try context.save()

        let fetched = try context.fetch(FetchDescriptor<OrbitoaTask>())
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.id, task.id)
        XCTAssertEqual(fetched.first?.title, title)
    }
}
