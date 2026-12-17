import Foundation
import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
import XCTest

@testable import OrbitoaApp

final class CalendarsViewsTests: XCTestCase {
    @MainActor
    func testCalendarSettingsAndRowViewsInstantiateCleanly() throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)

        let syncedConnection = CalendarConnection(
            provider: .appleEventKit,
            accountEmail: "alex@icloud.com",
            calendarIdentifier: "apple-home",
            calendarTitle: "Home",
            colorHex: "#8B78FF",
            isEnabled: true,
            isVisibleInTimeline: true,
            lastSyncedAt: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let pausedConnection = CalendarConnection(
            provider: .googleCalendar,
            accountEmail: "alex@gmail.com",
            calendarIdentifier: "google-work",
            calendarTitle: "Work Studio",
            colorHex: "#47C983",
            isEnabled: false,
            isVisibleInTimeline: false,
            lastSyncedAt: nil
        )
        container.mainContext.insert(syncedConnection)
        container.mainContext.insert(pausedConnection)
        try container.mainContext.save()

        let viewModel = CalendarsViewModel(
            appleClient: MockAppleCalendarClient(),
            googleClient: MockGoogleCalendarClient()
        )
        viewModel.errorMessage = "Sample permission warning"
        XCTAssertEqual(viewModel.errorMessage, "Sample permission warning")

        var toggledEnabledCount = 0
        var toggledVisibilityCount = 0
        let syncedRow = CalendarConnectionRow(
            connection: syncedConnection,
            onToggleEnabled: { toggledEnabledCount += 1 },
            onToggleVisibility: { toggledVisibilityCount += 1 }
        )
        let pausedRow = CalendarConnectionRow(
            connection: pausedConnection,
            onToggleEnabled: {},
            onToggleVisibility: {}
        )

        #if canImport(UIKit)
        hostAndLayout(CalendarSettingsView().modelContainer(container))
        hostAndLayout(CalendarSettingsView(viewModel: viewModel).modelContainer(container))
        hostAndLayout(syncedRow)
        hostAndLayout(pausedRow)
        #endif

        syncedRow.onToggleEnabled()
        syncedRow.onToggleVisibility()
        XCTAssertEqual(toggledEnabledCount, 1)
        XCTAssertEqual(toggledVisibilityCount, 1)
    }

    @MainActor
    func testGoogleAndAddCalendarSheetsInstantiateCleanly() {
        var capturedEmail = ""
        let googleSheet = GoogleCalendarConnectSheet(
            emailInput: .constant("alex@gmail.com"),
            isConnecting: false,
            errorMessage: nil
        ) { email in
            capturedEmail = email
        }
        googleSheet.onConnect("alex@gmail.com")
        XCTAssertEqual(capturedEmail, "alex@gmail.com")

        let busyErrorSheet = GoogleCalendarConnectSheet(
            emailInput: .constant(""),
            isConnecting: true,
            errorMessage: "Please enter a valid email address."
        ) { _ in }
        XCTAssertTrue(busyErrorSheet.isConnecting)
        XCTAssertEqual(busyErrorSheet.errorMessage, "Please enter a valid email address.")

        var addedDraft: CustomCalendarDraft?
        let addSheet = AddCalendarSheet(
            initialDraft: CustomCalendarDraft(
                title: "Studio",
                provider: .googleCalendar,
                accountEmail: "alex@gmail.com",
                colorHex: "#47C983",
                isVisibleInTimeline: true
            ),
            errorMessage: "Duplicate feed"
        ) { draft in
            addedDraft = draft
            return true
        }
        XCTAssertTrue(addSheet.onAdd(CustomCalendarDraft(title: "Studio")))
        XCTAssertEqual(addedDraft?.title, "Studio")
        XCTAssertEqual(addSheet.errorMessage, "Duplicate feed")

        #if canImport(UIKit)
        hostAndLayout(googleSheet)
        hostAndLayout(busyErrorSheet)
        hostAndLayout(addSheet)
        #endif
    }

    #if canImport(UIKit)
    @MainActor
    private func hostAndLayout<V: View>(_ view: V) {
        let controller = UIHostingController(rootView: view)
        controller.loadViewIfNeeded()
        controller.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        controller.view.layoutIfNeeded()
        XCTAssertNotNil(controller.view)
    }
    #endif
}
