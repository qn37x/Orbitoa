import Foundation
import XCTest

@testable import OrbitoaApp

final class CalendarProviderClientsTests: XCTestCase {
    func testAuthorizationStatusDisplayNamesAndFlags() {
        XCTAssertEqual(CalendarAuthorizationStatus.notDetermined.displayName, "Not Connected")
        XCTAssertFalse(CalendarAuthorizationStatus.notDetermined.isAuthorized)

        XCTAssertEqual(CalendarAuthorizationStatus.authorized.displayName, "Connected")
        XCTAssertTrue(CalendarAuthorizationStatus.authorized.isAuthorized)

        XCTAssertEqual(CalendarAuthorizationStatus.denied.displayName, "Access Denied")
        XCTAssertFalse(CalendarAuthorizationStatus.denied.isAuthorized)

        XCTAssertEqual(CalendarAuthorizationStatus.restricted.displayName, "Restricted")
        XCTAssertFalse(CalendarAuthorizationStatus.restricted.isAuthorized)
    }

    func testCalendarClientErrorDescriptions() {
        XCTAssertNotNil(CalendarClientError.permissionDenied.errorDescription)
        XCTAssertNotNil(CalendarClientError.invalidAccountEmail.errorDescription)
        XCTAssertNotNil(CalendarClientError.providerUnavailable.errorDescription)
        XCTAssertEqual(
            CalendarClientError.syncFailed("Network offline").errorDescription,
            "Network offline"
        )
        XCTAssertEqual(
            CalendarClientError.syncFailed("").errorDescription,
            "Calendar sync failed. Please try again."
        )
    }

    func testLocalGoogleClientConnectValidatesEmailAndReturnsFeeds() async throws {
        let client = LocalGoogleCalendarClient()

        do {
            _ = try await client.connectAccount(email: "not-valid")
            XCTFail("Expected invalidAccountEmail error")
        } catch let error as CalendarClientError {
            XCTAssertEqual(error, .invalidAccountEmail)
        }

        let calendars = try await client.connectAccount(email: "  Alex.Tester@GMAIL.com ")
        XCTAssertEqual(calendars.count, 3)
        XCTAssertEqual(calendars.map(\.title), ["Primary", "Work Studio", "Family & Shared"])
        XCTAssertTrue(calendars.allSatisfy { $0.provider == .googleCalendar })
        XCTAssertTrue(calendars.allSatisfy { $0.accountEmail == "alex.tester@gmail.com" })
        XCTAssertEqual(calendars.first?.isPrimary, true)
        XCTAssertEqual(calendars.first?.id, "google-alex.tester@gmail.com-primary")
        XCTAssertEqual(calendars.first?.colorHex, "#8B78FF")
        XCTAssertEqual(calendars.last?.isPrimary, false)
    }

    func testLocalGoogleClientFetchEventsFiltersByCalendarAndWindow() async throws {
        let client = LocalGoogleCalendarClient()
        let dayStart = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_700_000_000))
        let dayEnd = dayStart.addingTimeInterval(86_400)

        let events = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: [
                "google-alex@gmail.com-primary",
                "google-alex@gmail.com-work",
                "google-alex@gmail.com-family"
            ],
            from: dayStart,
            to: dayEnd
        )
        XCTAssertEqual(events.count, 4)
        XCTAssertTrue(events.allSatisfy { $0.provider == .googleCalendar })
        XCTAssertEqual(events.first?.id, "googleCalendar:google-alex@gmail.com-family-dinner")

        let seededWork = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: ["google-work", "unknown-feed"],
            from: dayStart,
            to: dayEnd
        )
        XCTAssertEqual(seededWork.count, 2)
        XCTAssertEqual(seededWork.map(\.title), ["Studio Standup", "Design Critique"])

        let emptyIDs = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: [],
            from: dayStart,
            to: dayEnd
        )
        XCTAssertTrue(emptyIDs.isEmpty)

        let invertedWindow = try await client.fetchEvents(
            accountEmail: "alex@gmail.com",
            calendarIDs: ["google-alex@gmail.com-primary"],
            from: dayEnd,
            to: dayStart
        )
        XCTAssertTrue(invertedWindow.isEmpty)

        await client.disconnectAccount(email: "alex@gmail.com")
    }
}
