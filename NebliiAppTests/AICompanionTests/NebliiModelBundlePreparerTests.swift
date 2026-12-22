import Foundation
import XCTest

@testable import NebliiApp

final class NebliiModelBundlePreparerTests: XCTestCase {
    private var tempRoot: URL?

    override func setUpWithError() throws {
        try super.setUpWithError()
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("NebliiBundlePreparerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        tempRoot = root
    }

    override func tearDownWithError() throws {
        if let tempRoot, FileManager.default.fileExists(atPath: tempRoot.path) {
            try FileManager.default.removeItem(at: tempRoot)
        }
        tempRoot = nil
        try super.tearDownWithError()
    }

    func testEnsureBundleWeightsLinksFlatFileIntoBundleDirectory() throws {
        let root = try XCTUnwrap(tempRoot)
        let weightsFile = root.appendingPathComponent("neblii-standard-vlm.safetensors", isDirectory: false)
        let payload = Data(repeating: 0xAB, count: 1024)
        try payload.write(to: weightsFile)

        let bundleDir = NebliiModelBundlePreparer.bundleDirectoryURL(for: weightsFile)
        XCTAssertEqual(bundleDir.lastPathComponent, "neblii-standard-vlm")

        try NebliiModelBundlePreparer.ensureBundleWeights(from: weightsFile, into: bundleDir)

        let linkedWeights = bundleDir.appendingPathComponent("model.safetensors", isDirectory: false)
        XCTAssertTrue(FileManager.default.fileExists(atPath: linkedWeights.path))
        XCTAssertEqual(try Data(contentsOf: linkedWeights), payload)

        NebliiModelBundlePreparer.removeBundleDirectory(for: weightsFile)
        XCTAssertFalse(FileManager.default.fileExists(atPath: bundleDir.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: weightsFile.path))
    }

    func testEnsureValidProcessorConfigInjectsMissingProcessorClass() throws {
        let root = try XCTUnwrap(tempRoot)
        let bundleDir = root.appendingPathComponent("bundle", isDirectory: true)
        try FileManager.default.createDirectory(at: bundleDir, withIntermediateDirectories: true)
        let preprocessorURL = bundleDir.appendingPathComponent("preprocessor_config.json", isDirectory: false)
        let original = #"{"image_processor_type":"Qwen2VLImageProcessor","patch_size":16}"#
        try Data(original.utf8).write(to: preprocessorURL)

        try NebliiModelBundlePreparer.ensureValidProcessorConfig(in: bundleDir)

        let updatedData = try Data(contentsOf: preprocessorURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: updatedData) as? [String: Any])
        XCTAssertEqual(json["processor_class"] as? String, "Qwen3VLProcessor")
        XCTAssertEqual(json["patch_size"] as? Int, 16)
    }

    func testEnsureValidProcessorConfigSynthesizesFallbackWhenAbsent() throws {
        let root = try XCTUnwrap(tempRoot)
        let bundleDir = root.appendingPathComponent("empty-bundle", isDirectory: true)
        try FileManager.default.createDirectory(at: bundleDir, withIntermediateDirectories: true)

        try NebliiModelBundlePreparer.ensureValidProcessorConfig(in: bundleDir)

        let preprocessorURL = bundleDir.appendingPathComponent("preprocessor_config.json", isDirectory: false)
        XCTAssertTrue(FileManager.default.fileExists(atPath: preprocessorURL.path))
        let data = try Data(contentsOf: preprocessorURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["processor_class"] as? String, "Qwen3VLProcessor")
        XCTAssertEqual(json["merge_size"] as? Int, 2)
    }
}
