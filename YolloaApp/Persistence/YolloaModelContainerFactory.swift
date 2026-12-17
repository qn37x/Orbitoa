import Foundation
import SwiftData

/// Storage tier selected when initializing the SwiftData `ModelContainer`.
public enum YolloaModelStorageTier: Equatable, Sendable {
    case appGroup(URL)
    case localSandbox(URL)
    case inMemory
}

/// Factory for configuring the shared SwiftData `ModelContainer` with 3-tier storage fallback.
public enum YolloaModelContainerFactory {
    public static let storeFileName = "Yolloa.store"

    public static var schemaTypes: [any PersistentModel.Type] {
        [
            YolloaTask.self,
            SubTask.self,
            TaskList.self,
            RoutineTemplate.self,
            RoutineStep.self,
            FocusSessionRecord.self,
            MoodReflection.self,
            TrophyRecord.self,
            CalendarConnection.self,
            UserProfile.self,
            YolloaChatSession.self,
            YolloaChatMessage.self
        ]
    }

    /// Creates a `ModelContainer` using the resilient 3-tier storage strategy.
    public static func makeContainer(
        inMemory: Bool = false,
        appGroupIdentifier: String = YolloaAppGroup.identifier,
        appGroupContainerURLProvider: (String) -> URL? = {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
        },
        applicationSupportDirectoryProvider: () throws -> URL = {
            try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
        },
        fileManager: FileManager = .default
    ) throws -> ModelContainer {
        try makeContainerWithTier(
            inMemory: inMemory,
            appGroupIdentifier: appGroupIdentifier,
            appGroupContainerURLProvider: appGroupContainerURLProvider,
            applicationSupportDirectoryProvider: applicationSupportDirectoryProvider,
            fileManager: fileManager
        ).container
    }

    /// Creates a `ModelContainer` and reports the `YolloaModelStorageTier` actually used.
    public static func makeContainerWithTier(
        inMemory: Bool = false,
        appGroupIdentifier: String = YolloaAppGroup.identifier,
        appGroupContainerURLProvider: (String) -> URL? = {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0)
        },
        applicationSupportDirectoryProvider: () throws -> URL = {
            try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
        },
        fileManager: FileManager = .default
    ) throws -> (container: ModelContainer, tier: YolloaModelStorageTier) {
        let schema = Schema(schemaTypes)
        if inMemory {
            return try makeInMemoryContainer(schema: schema)
        }

        if let groupBaseURL = appGroupContainerURLProvider(appGroupIdentifier) {
            let groupSupportDir = groupBaseURL
                .appendingPathComponent("Library", isDirectory: true)
                .appendingPathComponent("Application Support", isDirectory: true)
            if let result = try? makePersistentContainer(
                schema: schema,
                in: groupSupportDir,
                fileManager: fileManager
            ) {
                return (result.container, .appGroup(result.storeURL))
            }
        }

        if let appSupportDir = try? applicationSupportDirectoryProvider() {
            let localStoreDir = appSupportDir.appendingPathComponent("Yolloa", isDirectory: true)
            if let result = try? makePersistentContainer(
                schema: schema,
                in: localStoreDir,
                fileManager: fileManager
            ) {
                return (result.container, .localSandbox(result.storeURL))
            }
        }

        return try makeInMemoryContainer(schema: schema)
    }

    private static func makePersistentContainer(
        schema: Schema,
        in directoryURL: URL,
        fileManager: FileManager
    ) throws -> (container: ModelContainer, storeURL: URL) {
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        let storeURL = directoryURL.appendingPathComponent(storeFileName)
        let configuration = ModelConfiguration(
            schema: schema,
            url: storeURL,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: configuration)
        return (container, storeURL)
    }

    private static func makeInMemoryContainer(
        schema: Schema
    ) throws -> (container: ModelContainer, tier: YolloaModelStorageTier) {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(for: schema, configurations: configuration)
        return (container, .inMemory)
    }
}
