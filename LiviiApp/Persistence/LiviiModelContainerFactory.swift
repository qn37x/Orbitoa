import Foundation
import SwiftData

/// Versioned baseline SwiftData schema for Livii enabling safe future schema migrations.
public enum LiviiSchemaV1: VersionedSchema {
    public static var versionIdentifier: Schema.Version {
        Schema.Version(1, 0, 0)
    }

    public static var models: [any PersistentModel.Type] {
        LiviiModelContainerFactory.schemaTypes
    }
}

/// Migration plan registered with SwiftData `ModelContainer` to support future schema evolutions.
public enum LiviiMigrationPlan: SchemaMigrationPlan {
    public static var schemas: [any VersionedSchema.Type] {
        [LiviiSchemaV1.self]
    }

    public static var stages: [MigrationStage] {
        []
    }
}

/// Storage tier selected when initializing the SwiftData `ModelContainer`.
public enum LiviiModelStorageTier: Equatable, Sendable {
    case appGroup(URL)
    case localSandbox(URL)
    case inMemory
}

/// Factory for configuring the shared SwiftData `ModelContainer` with 3-tier storage fallback.
public enum LiviiModelContainerFactory {
    public static let storeFileName = "Livii.store"

    public static var schemaTypes: [any PersistentModel.Type] {
        [
            LiviiTask.self,
            SubTask.self,
            TaskList.self,
            RoutineTemplate.self,
            RoutineStep.self,
            FocusSessionRecord.self,
            MoodReflection.self,
            CalendarConnection.self,
            UserProfile.self,
            LiviiChatSession.self,
            LiviiChatMessage.self
        ]
    }

    /// Creates a `ModelContainer` using the resilient 3-tier storage strategy.
    public static func makeContainer(
        inMemory: Bool = false,
        appGroupIdentifier: String = LiviiAppGroup.identifier,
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

    /// Creates a `ModelContainer` and reports the `LiviiModelStorageTier` actually used.
    public static func makeContainerWithTier(
        inMemory: Bool = false,
        appGroupIdentifier: String = LiviiAppGroup.identifier,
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
    ) throws -> (container: ModelContainer, tier: LiviiModelStorageTier) {
        let schema = Schema(versionedSchema: LiviiSchemaV1.self)
        if inMemory {
            return try makeInMemoryContainer(schema: schema)
        }

        if let groupBaseURL = appGroupContainerURLProvider(appGroupIdentifier) {
            let groupSupportDir = groupBaseURL
                .appendingPathComponent("Library", isDirectory: true)
                .appendingPathComponent("Application Support", isDirectory: true)
            do {
                let result = try makePersistentContainer(
                    schema: schema,
                    in: groupSupportDir,
                    fileManager: fileManager
                )
                return (result.container, .appGroup(result.storeURL))
            } catch {
                LiviiLog.error(category: "PersistenceFactory",
                    "App Group SwiftData store initialization failed: \(error.localizedDescription)"
                )
            }
        }

        do {
            let appSupportDir = try applicationSupportDirectoryProvider()
            let localStoreDir = appSupportDir.appendingPathComponent("Livii", isDirectory: true)
            let result = try makePersistentContainer(
                schema: schema,
                in: localStoreDir,
                fileManager: fileManager
            )
            return (result.container, .localSandbox(result.storeURL))
        } catch {
            LiviiLog.error(category: "PersistenceFactory",
                "Local sandbox SwiftData store init failed; using in-memory: \(error.localizedDescription)"
            )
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
        let container = try ModelContainer(
            for: schema,
            migrationPlan: LiviiMigrationPlan.self,
            configurations: configuration
        )
        return (container, storeURL)
    }

    private static func makeInMemoryContainer(
        schema: Schema
    ) throws -> (container: ModelContainer, tier: LiviiModelStorageTier) {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        let container = try ModelContainer(
            for: schema,
            migrationPlan: LiviiMigrationPlan.self,
            configurations: configuration
        )
        return (container, .inMemory)
    }
}
