import Foundation
import XCTest

@testable import NebliiApp

final class NebliiConfigurationTests: XCTestCase {
    private func requiredInfoString(forKey key: String, in bundle: Bundle = .main) throws -> String {
        let objectValue = bundle.object(forInfoDictionaryKey: key)
        let dictValue = bundle.infoDictionary?[key]
        let rawString = try XCTUnwrap(
            (objectValue as? String) ?? (dictValue as? String),
            "Expected Info.plist key '\(key)' to be present as a String in Bundle.main"
        )
        let trimmed = rawString.trimmingCharacters(in: .whitespacesAndNewlines)
        XCTAssertFalse(trimmed.isEmpty, "Expected Info.plist key '\(key)' not to be empty or whitespace-only")
        XCTAssertEqual(
            rawString,
            trimmed,
            "Expected Info.plist key '\(key)' not to have leading or trailing whitespace"
        )
        return trimmed
    }

    func testBundleMainContainsRequiredUsageDescriptions() throws {
        let microphoneDescription = try requiredInfoString(forKey: "NSMicrophoneUsageDescription")
        let cameraDescription = try requiredInfoString(forKey: "NSCameraUsageDescription")
        let photoLibraryDescription = try requiredInfoString(forKey: "NSPhotoLibraryUsageDescription")

        XCTAssertFalse(microphoneDescription.isEmpty)
        XCTAssertFalse(cameraDescription.isEmpty)
        XCTAssertFalse(photoLibraryDescription.isEmpty)

        XCTAssertGreaterThanOrEqual(microphoneDescription.count, 20)
        XCTAssertGreaterThanOrEqual(cameraDescription.count, 20)
        XCTAssertGreaterThanOrEqual(photoLibraryDescription.count, 20)

        let uniqueDescriptions = Set([microphoneDescription, cameraDescription, photoLibraryDescription])
        XCTAssertEqual(uniqueDescriptions.count, 3)
    }

    func testUsageDescriptionsExplainLocalPlanningPurposes() throws {
        let microphone = try requiredInfoString(forKey: "NSMicrophoneUsageDescription").lowercased()
        let camera = try requiredInfoString(forKey: "NSCameraUsageDescription").lowercased()
        let photoLibrary = try requiredInfoString(forKey: "NSPhotoLibraryUsageDescription").lowercased()

        XCTAssertTrue(microphone.contains("microphone") || microphone.contains("voice"))
        XCTAssertTrue(microphone.contains("ai") || microphone.contains("planning"))
        XCTAssertTrue(camera.contains("camera"))
        XCTAssertTrue(camera.contains("local"))
        XCTAssertTrue(camera.contains("ai") || camera.contains("planning"))
        XCTAssertTrue(photoLibrary.contains("photo"))
        XCTAssertTrue(photoLibrary.contains("local"))
        XCTAssertTrue(photoLibrary.contains("ai") || photoLibrary.contains("planning"))
    }

    func testNebliiURLSchemeRemainsRegistered() throws {
        let urlTypes = try XCTUnwrap(
            Bundle.main.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]],
            "Expected CFBundleURLTypes array in Bundle.main"
        )
        XCTAssertFalse(urlTypes.isEmpty)
        XCTAssertEqual(urlTypes.count, 1)

        let nebliiEntry = urlTypes.first(where: { entry in
            guard let schemes = entry["CFBundleURLSchemes"] as? [String] else {
                return false
            }
            return schemes.contains("neblii")
        })

        let registeredEntry = try XCTUnwrap(nebliiEntry, "Expected 'neblii' URL scheme entry in CFBundleURLTypes")
        let schemes = try XCTUnwrap(registeredEntry["CFBundleURLSchemes"] as? [String])
        XCTAssertTrue(schemes.contains("neblii"))
        XCTAssertEqual(schemes, ["neblii"])
        XCTAssertEqual(registeredEntry["CFBundleTypeRole"] as? String, "Editor")
        XCTAssertEqual(registeredEntry["CFBundleURLName"] as? String, "com.neblii.app")

        let deepLinkURL = try XCTUnwrap(URL(string: "neblii://companion"))
        XCTAssertEqual(deepLinkURL.scheme, "neblii")
    }

    func testSupportingPermissionsAndMetadataRemainIntact() throws {
        let speechDescription = try requiredInfoString(forKey: "NSSpeechRecognitionUsageDescription")
        let calendarsDescription = try requiredInfoString(forKey: "NSCalendarsUsageDescription")
        let calendarsFullDescription = try requiredInfoString(forKey: "NSCalendarsFullAccessUsageDescription")

        XCTAssertFalse(speechDescription.isEmpty)
        XCTAssertFalse(calendarsDescription.isEmpty)
        XCTAssertFalse(calendarsFullDescription.isEmpty)

        XCTAssertGreaterThanOrEqual(speechDescription.count, 20)
        XCTAssertGreaterThanOrEqual(calendarsDescription.count, 20)
        XCTAssertGreaterThanOrEqual(calendarsFullDescription.count, 20)

        XCTAssertTrue(speechDescription.lowercased().contains("speech"))
        XCTAssertTrue(calendarsDescription.lowercased().contains("calendar"))
        XCTAssertTrue(calendarsFullDescription.lowercased().contains("calendar"))
        XCTAssertNotEqual(speechDescription, calendarsDescription)

        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.neblii.app")
        XCTAssertEqual(try requiredInfoString(forKey: "CFBundleDisplayName"), "Neblii")
        XCTAssertEqual(try requiredInfoString(forKey: "CFBundleShortVersionString"), "1.0")
        XCTAssertEqual(try requiredInfoString(forKey: "CFBundleVersion"), "1")
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "LSRequiresIPhoneOS") as? Bool, true)
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "NSSupportsLiveActivities") as? Bool, true)
    }
}
