#if canImport(CryptoKit)
import CryptoKit
#endif
import Foundation

/// Pre-flight disk-space checks and constant-memory streaming SHA-256 verification for on-device model weights.
public enum LiviiModelIntegrityVerifier: Sendable {
    public static let defaultHeadroomBytes: Int64 = 512_000_000
    public static let defaultChunkSize = 1_048_576

    /// Returns available disk capacity in bytes for the volume backing `directoryURL`, or `nil` if unavailable.
    public static func availableDiskBytes(at directoryURL: URL) -> Int64? {
        let keys: Set<URLResourceKey> = [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let values = try? directoryURL.resourceValues(forKeys: keys) else {
            return nil
        }
        if let important = values.volumeAvailableCapacityForImportantUsage {
            return important
        }
        if let standard = values.volumeAvailableCapacity {
            return Int64(standard)
        }
        return nil
    }

    /// Computes minimum free disk space required before downloading `tier` (model size + safety headroom).
    public static func minimumRequiredDiskBytes(
        for tier: LiviiModelTier,
        headroomBytes: Int64 = defaultHeadroomBytes
    ) -> Int64 {
        tier.expectedApproximateBytes + max(0, headroomBytes)
    }

    /// Computes lowercase hex SHA-256 digest of `fileURL` using bounded chunked I/O (safe for multi-GB files).
    public static func sha256Hex(
        of fileURL: URL,
        chunkSize: Int = defaultChunkSize
    ) throws -> String {
        #if canImport(CryptoKit)
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }

        var hasher = SHA256()
        let boundedChunk = max(4096, chunkSize)
        while true {
            let chunk = try handle.read(upToCount: boundedChunk) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        let digest = hasher.finalize()
        return digest.map { String(format: "%02x", $0) }.joined()
        #else
        _ = fileURL
        _ = chunkSize
        return ""
        #endif
    }

    /// Verifies `fileURL` against an optional expected SHA-256 hex string (returns `true` when unpinned).
    public static func verifySHA256(
        of fileURL: URL,
        expectedSHA256: String?
    ) throws -> Bool {
        guard let expected = expectedSHA256?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased(),
            !expected.isEmpty else {
            return true
        }
        let actual = try sha256Hex(of: fileURL)
        return actual == expected
    }
}

/// Resolves on-device model storage locations and marks them excluded from iCloud backups.
public enum ModelStorageLocator: Sendable {
    public static func modelsDirectoryURL(
        fileManager: FileManager = .default,
        baseDirectory: URL? = nil
    ) throws -> URL {
        let rootDirectory: URL
        if let baseDirectory {
            rootDirectory = baseDirectory
        } else if let appSupport = try? fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ) {
            rootDirectory = appSupport
        } else {
            throw ModelDownloadError.storageUnavailable
        }
        let directoryURL = rootDirectory.appendingPathComponent(LiviiModelSpec.modelsDirectoryName, isDirectory: true)
        if !fileManager.fileExists(atPath: directoryURL.path) {
            try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        try markExcludedFromBackup(directoryURL)
        return directoryURL
    }

    public static func modelFileURL(
        tier: LiviiModelTier = .compact2B,
        fileManager: FileManager = .default,
        baseDirectory: URL? = nil
    ) throws -> URL {
        try modelsDirectoryURL(fileManager: fileManager, baseDirectory: baseDirectory)
            .appendingPathComponent(LiviiModelSpec.modelFileName(for: tier), isDirectory: false)
    }

    public static func resumeDataFileURL(
        tier: LiviiModelTier = .compact2B,
        fileManager: FileManager = .default,
        baseDirectory: URL? = nil
    ) throws -> URL {
        try modelsDirectoryURL(fileManager: fileManager, baseDirectory: baseDirectory)
            .appendingPathComponent(LiviiModelSpec.resumeFileName(for: tier), isDirectory: false)
    }

    public static func markExcludedFromBackup(_ url: URL) throws {
        var targetURL = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try targetURL.setResourceValues(values)
    }

    static func fileSizeBytes(at url: URL, fileManager: FileManager) -> Int64 {
        guard fileManager.fileExists(atPath: url.path),
              let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              (attributes[.type] as? FileAttributeType) == .typeRegular else { return 0 }
        return (attributes[.size] as? NSNumber)?.int64Value ?? 0
    }
}
