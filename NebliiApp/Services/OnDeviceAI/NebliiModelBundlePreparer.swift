import Foundation
#if canImport(os)
import os
#endif

/// Prepares a complete local MLX model directory from downloaded weights and Hugging Face metadata files.
public enum NebliiModelBundlePreparer: Sendable {
    public static let requiredMetadataFiles: [String] = [
        "config.json",
        "tokenizer.json",
        "tokenizer_config.json"
    ]

    public static let optionalMetadataFiles: [String] = [
        "preprocessor_config.json",
        "processor_config.json",
        "generation_config.json",
        "chat_template.jinja",
        "model.safetensors.index.json",
        "video_preprocessor_config.json"
    ]

    private static let invalidHeaderPrefixes = ["<!doctype", "<html", "<?xml", "{\"error\""]

    #if canImport(os)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.neblii.app",
        category: "NebliiModelBundlePreparer"
    )
    #endif

    /// Resolves the local MLX bundle directory paired with a weights file path or existing bundle directory.
    public static func bundleDirectoryURL(for modelURL: URL) -> URL {
        var isDir: ObjCBool = false
        if FileManager.default.fileExists(atPath: modelURL.path, isDirectory: &isDir), isDir.boolValue {
            return modelURL
        }
        let stem = modelURL.deletingPathExtension().lastPathComponent
        let dirName = stem.isEmpty ? "neblii-mlx-bundle" : stem
        return modelURL.deletingLastPathComponent().appendingPathComponent(dirName, isDirectory: true)
    }

    /// Ensures a local MLX bundle directory contains weights, tokenizer/config JSONs,
    /// and any optional processor patch declared by `descriptor`.
    public static func prepareLocalBundleDirectory(
        modelURL: URL,
        modelIdentifier: String,
        descriptor: NebliiModelDescriptor? = nil,
        fileManager: FileManager = .default,
        urlSession: URLSession = .shared
    ) async throws -> URL {
        let bundleDir = bundleDirectoryURL(for: modelURL)
        let weightsName = descriptor?.weightsFileName ?? "model.safetensors"
        try ensureBundleWeights(
            from: modelURL,
            into: bundleDir,
            weightsFileName: weightsName,
            fileManager: fileManager
        )
        try await fetchMissingMetadataFiles(
            into: bundleDir,
            modelIdentifier: modelIdentifier,
            modality: descriptor?.modality ?? .vlm,
            fileManager: fileManager,
            urlSession: urlSession
        )
        if let patch = descriptor?.processorPatch {
            try ensureValidProcessorConfig(in: bundleDir, patch: patch, fileManager: fileManager)
        }
        return bundleDir
    }

    /// Links or validates weights inside `bundleDir` without duplicating the multi-GB weights file.
    public static func ensureBundleWeights(
        from modelURL: URL,
        into bundleDir: URL,
        weightsFileName: String = "model.safetensors",
        fileManager: FileManager = .default
    ) throws {
        var isDir: ObjCBool = false
        if fileManager.fileExists(atPath: modelURL.path, isDirectory: &isDir), isDir.boolValue {
            let weights = modelURL.appendingPathComponent(weightsFileName, isDirectory: false)
            let indexFile = modelURL.appendingPathComponent("model.safetensors.index.json", isDirectory: false)
            guard fileManager.fileExists(atPath: weights.path) || fileManager.fileExists(atPath: indexFile.path) else {
                throw NebliiPlannerEngineError.modelFileCorrupted(modelURL.path)
            }
            return
        }

        guard fileManager.fileExists(atPath: modelURL.path) else {
            throw NebliiPlannerEngineError.modelFileMissing(modelURL.path)
        }
        if !fileManager.fileExists(atPath: bundleDir.path) {
            try fileManager.createDirectory(at: bundleDir, withIntermediateDirectories: true)
        }
        excludeFromBackupLogged(bundleDir)

        let targetWeightsURL = bundleDir.appendingPathComponent(weightsFileName, isDirectory: false)
        let sourceSize = ModelStorageLocator.fileSizeBytes(at: modelURL, fileManager: fileManager)
        let existingSize = ModelStorageLocator.fileSizeBytes(at: targetWeightsURL, fileManager: fileManager)
        if existingSize > 0 && existingSize == sourceSize {
            return
        }
        if fileManager.fileExists(atPath: targetWeightsURL.path) {
            do {
                try fileManager.removeItem(at: targetWeightsURL)
            } catch {
                let name = targetWeightsURL.lastPathComponent
                logWarning("Failed removing stale weights link at \(name): \(error.localizedDescription)")
            }
        }
        do {
            try fileManager.linkItem(at: modelURL, to: targetWeightsURL)
        } catch {
            try fileManager.createSymbolicLink(at: targetWeightsURL, withDestinationURL: modelURL)
        }
    }

    /// Applies an architecture-specific `processor_class` patch only when explicitly requested by the model descriptor.
    public static func ensureValidProcessorConfig(
        in bundleDir: URL,
        patch: NebliiProcessorPatch = .qwen3VL,
        fileManager: FileManager = .default
    ) throws {
        let preprocessorURL = bundleDir.appendingPathComponent("preprocessor_config.json", isDirectory: false)
        let processorURL = bundleDir.appendingPathComponent("processor_config.json", isDirectory: false)

        if fileManager.fileExists(atPath: preprocessorURL.path) {
            try patchProcessorClassIfNeeded(at: preprocessorURL, processorClass: patch.processorClass)
            return
        }
        if fileManager.fileExists(atPath: processorURL.path) {
            try patchProcessorClassIfNeeded(at: processorURL, processorClass: patch.processorClass)
            return
        }

        let fallbackConfig: [String: Any] = [
            "processor_class": patch.processorClass,
            "image_processor_type": patch.imageProcessorType,
            "do_convert_rgb": true,
            "do_normalize": true,
            "do_rescale": true,
            "do_resize": true,
            "image_mean": [0.5, 0.5, 0.5],
            "image_std": [0.5, 0.5, 0.5],
            "merge_size": 2,
            "patch_size": 16,
            "temporal_patch_size": 2,
            "min_pixels": 3136,
            "max_pixels": 12_845_056,
            "rescale_factor": 0.00392156862745098
        ]
        let data = try JSONSerialization.data(withJSONObject: fallbackConfig, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: preprocessorURL, options: .atomic)
        excludeFromBackupLogged(preprocessorURL)
    }

    /// Removes the sibling bundle directory when the user deletes or invalidates a downloaded model.
    public static func removeBundleDirectory(for modelURL: URL, fileManager: FileManager = .default) {
        let bundleDir = bundleDirectoryURL(for: modelURL)
        guard bundleDir.standardizedFileURL != modelURL.standardizedFileURL,
              fileManager.fileExists(atPath: bundleDir.path) else { return }
        do {
            try fileManager.removeItem(at: bundleDir)
        } catch {
            logWarning("Failed removing bundle directory \(bundleDir.lastPathComponent): \(error.localizedDescription)")
        }
    }
}

private extension NebliiModelBundlePreparer {
    /// Downloads missing required & optional metadata concurrently via structured TaskGroups.
    static func fetchMissingMetadataFiles(
        into bundleDir: URL,
        modelIdentifier: String,
        modality: NebliiModelModality,
        fileManager: FileManager,
        urlSession: URLSession
    ) async throws {
        let missingRequired = requiredMetadataFiles.filter { fileName in
            !isValidLocalMetadataFile(
                at: bundleDir.appendingPathComponent(fileName, isDirectory: false),
                fileManager: fileManager
            )
        }

        if !missingRequired.isEmpty {
            try await withThrowingTaskGroup(of: (String, Data).self) { group in
                for fileName in missingRequired {
                    guard let url = huggingFaceFileURL(repo: modelIdentifier, fileName: fileName) else {
                        throw NebliiPlannerEngineError.initializationFailed("Invalid metadata URL for \(fileName)")
                    }
                    group.addTask {
                        let data = try await downloadFile(from: url, using: urlSession)
                        return (fileName, data)
                    }
                }
                for try await (fileName, data) in group {
                    let destination = bundleDir.appendingPathComponent(fileName, isDirectory: false)
                    try writeMetadataFile(data, to: destination)
                }
            }
        }

        let candidateOptional = modality == .vlm
            ? optionalMetadataFiles
            : ["generation_config.json", "chat_template.jinja", "model.safetensors.index.json"]

        let missingOptional = candidateOptional.filter { fileName in
            !isValidLocalMetadataFile(
                at: bundleDir.appendingPathComponent(fileName, isDirectory: false),
                fileManager: fileManager
            )
        }

        if !missingOptional.isEmpty {
            await withTaskGroup(of: Void.self) { group in
                for fileName in missingOptional {
                    guard let url = huggingFaceFileURL(repo: modelIdentifier, fileName: fileName) else { continue }
                    let destination = bundleDir.appendingPathComponent(fileName, isDirectory: false)
                    group.addTask {
                        do {
                            let data = try await downloadFile(from: url, using: urlSession)
                            try writeMetadataFile(data, to: destination)
                        } catch {
                            logDebug("Skipped optional metadata file \(fileName): \(error.localizedDescription)")
                        }
                    }
                }
            }
        }
    }

    static func huggingFaceFileURL(repo: String, fileName: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "huggingface.co"
        components.path = "/\(repo)/resolve/main/\(fileName)"
        return components.url
    }

    static func downloadFile(from url: URL, using urlSession: URLSession) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 45
        let (data, response) = try await urlSession.data(for: request)
        guard let http = response as? HTTPURLResponse, (200 ... 299).contains(http.statusCode) else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? -1
            throw ModelDownloadError.invalidHTTPStatus(code)
        }
        guard !data.isEmpty, !hasInvalidMetadataHeader(data) else {
            throw ModelDownloadError.corruptedDownloadedFile
        }
        return data
    }

    static func writeMetadataFile(_ data: Data, to destination: URL) throws {
        try data.write(to: destination, options: .atomic)
        excludeFromBackupLogged(destination)
    }

    static func isValidLocalMetadataFile(at url: URL, fileManager: FileManager) -> Bool {
        guard ModelStorageLocator.fileSizeBytes(at: url, fileManager: fileManager) > 0,
              let handle = try? FileHandle(forReadingFrom: url) else {
            return false
        }
        defer { try? handle.close() }
        guard let prefix = try? handle.read(upToCount: 64) else { return false }
        return !prefix.isEmpty && !hasInvalidMetadataHeader(prefix)
    }

    static func hasInvalidMetadataHeader(_ data: Data) -> Bool {
        let prefixData = data.prefix(64)
        guard let text = String(data: prefixData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return false
        }
        return invalidHeaderPrefixes.contains { text.hasPrefix($0) }
    }

    static func patchProcessorClassIfNeeded(at url: URL, processorClass: String) throws {
        let rawData = try Data(contentsOf: url)
        guard var jsonObject = try JSONSerialization.jsonObject(with: rawData) as? [String: Any] else {
            return
        }
        if let existing = jsonObject["processor_class"] as? String,
           !existing.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return
        }
        jsonObject["processor_class"] = processorClass
        let updated = try JSONSerialization.data(withJSONObject: jsonObject, options: [.prettyPrinted, .sortedKeys])
        try updated.write(to: url, options: .atomic)
        excludeFromBackupLogged(url)
    }

    static func excludeFromBackupLogged(_ url: URL) {
        do {
            try ModelStorageLocator.markExcludedFromBackup(url)
        } catch {
            logWarning("Backup exclusion failed for \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    static func logDebug(_ message: String) {
        #if canImport(os)
        logger.debug("\(message, privacy: .public)")
        #else
        _ = message
        #endif
    }

    static func logWarning(_ message: String) {
        #if canImport(os)
        logger.warning("\(message, privacy: .public)")
        #else
        _ = message
        #endif
    }
}
