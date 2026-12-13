import AuthenticationServices
import Foundation
import SwiftData
import SwiftUI
import XCTest

@testable import YolloaApp

final class AuthValidationAndAccountTests: XCTestCase {
    func testEmailValidatorAcceptsValidAndRejectsInvalidEmails() {
        let validEmails = [
            "alex@yolloa.app",
            "  Alex.Planner+ios@sub.domain.co.uk  ",
            "user_name-1@example.org",
            "a@b.io"
        ]
        for email in validEmails {
            XCTAssertTrue(AuthEmailValidator.isValid(email), "Expected valid: \(email)")
        }
        XCTAssertEqual(
            AuthEmailValidator.normalize("  Alex@Yolloa.APP \n"),
            "alex@yolloa.app"
        )

        let invalidEmails = [
            "",
            "   ",
            "not-an-email",
            "missing-domain@",
            "@missing-local.com",
            "double@@example.com",
            "space in@example.com",
            "leading.@example.com",
            ".leading@example.com",
            "two..dots@example.com",
            "user@.leadingdot.com",
            "user@trailingdot.com.",
            "user@localhost",
            "user@-badlabel.com",
            "user@badlabel-.com",
            "user@domain.c",
            "user@domain..com",
            String(repeating: "a", count: 65) + "@example.com",
            "user@" + String(repeating: "a", count: 250) + ".com"
        ]
        for email in invalidEmails {
            XCTAssertFalse(AuthEmailValidator.isValid(email), "Expected invalid: \(email)")
        }

        XCTAssertEqual(AuthEmailValidator.validate("   "), .failure(.empty))
        XCTAssertEqual(
            AuthEmailValidator.validate(String(repeating: "a", count: 255) + "@b.com"),
            .failure(.tooLong)
        )
        XCTAssertEqual(AuthEmailValidator.validate("bad@localhost"), .failure(.invalidFormat))
    }

    @MainActor
    func testEmailSignInValidationAndPersistence() async throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile()
        context.insert(profile)
        try context.save()

        let authVM = AuthViewModel()

        // Invalid email rejected
        let badEmailOK = authVM.signInWithEmail(
            email: "invalid-email",
            password: "password123",
            profile: profile,
            context: context
        )
        XCTAssertFalse(badEmailOK)
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertNotNil(authVM.errorMessage)

        // Short or blank password rejected
        let shortPassOK = authVM.signInWithEmail(
            email: "alex@yolloa.app",
            password: "short",
            profile: profile,
            context: context
        )
        XCTAssertFalse(shortPassOK)
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertNotNil(authVM.errorMessage)

        // Valid sign in succeeds and clears password
        authVM.passwordInput = "calmFocus2026"
        let success = authVM.signInWithEmail(
            email: "  Alex.Rivera@Yolloa.app ",
            password: "calmFocus2026",
            profile: profile,
            context: context
        )
        XCTAssertTrue(success)
        XCTAssertTrue(profile.isAuthenticated)
        XCTAssertEqual(profile.email, "alex.rivera@yolloa.app")
        XCTAssertEqual(profile.authProvider, "email")
        XCTAssertEqual(profile.displayName, "Alex.rivera")
        XCTAssertNil(authVM.errorMessage)
        XCTAssertTrue(authVM.passwordInput.isEmpty)
    }

    @MainActor
    func testAppleSignInResultHandlingAndCredentialMapping() async throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile()
        context.insert(profile)
        try context.save()

        let authVM = AuthViewModel()

        // User cancellation should not show an error banner
        let cancelError = ASAuthorizationError(.canceled)
        authVM.signInWithAppleResult(.failure(cancelError))
        XCTAssertNil(authVM.errorMessage)

        // Non-cancel failure surfaces friendly error
        let unknownError = NSError(domain: "AuthTest", code: 42, userInfo: nil)
        authVM.signInWithAppleResult(.failure(unknownError))
        XCTAssertNotNil(authVM.errorMessage)

        // First Apple sign-in populates full name and email
        var components = PersonNameComponents()
        components.givenName = "Mina"
        components.familyName = "Sol"
        try authVM.applyAppleCredential(
            userIdentifier: "apple-user-1",
            email: "Mina@iCloud.com",
            fullName: components,
            profile: profile,
            context: context
        )
        XCTAssertTrue(profile.isAuthenticated)
        XCTAssertEqual(profile.authProvider, "apple")
        XCTAssertEqual(profile.email, "mina@icloud.com")
        XCTAssertEqual(profile.displayName, "Mina Sol")
        XCTAssertNil(authVM.errorMessage)
        XCTAssertEqual(vmOrNil(authVM.errorMessage), nil)

        // Repeat sign-in with nil email/name preserves existing profile details
        try authVM.applyAppleCredential(
            userIdentifier: "apple-user-1",
            email: nil,
            fullName: nil,
            profile: profile,
            context: context
        )
        XCTAssertEqual(profile.email, "mina@icloud.com")
        XCTAssertEqual(profile.displayName, "Mina Sol")
    }

    @MainActor
    func testGuestSignOutAndAccountDeletionReset() async throws {
        let container = try YolloaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        try YolloaSeedStore.seedIfNeeded(in: context)
        let profile = try XCTUnwrap(try context.fetch(FetchDescriptor<UserProfile>()).first)

        let authVM = AuthViewModel()
        authVM.continueAsGuest(profile: profile, context: context)
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertEqual(profile.authProvider, "guest")

        _ = authVM.signInWithEmail(
            email: "sam@yolloa.app",
            password: "password123",
            profile: profile,
            context: context
        )
        XCTAssertTrue(profile.isAuthenticated)

        // Sign out clears auth session while keeping local tasks intact
        authVM.signOut(profile: profile, context: context)
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertEqual(profile.authProvider, "local")
        XCTAssertTrue(profile.email.isEmpty)
        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<YolloaTask>()), 0)

        // Delete account resets all persisted SwiftData models via YolloaSeedStore.resetAllData
        try authVM.deleteAccount(profile: profile, context: context)
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertFalse(profile.hasCompletedOnboarding)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<YolloaTask>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<RoutineTemplate>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<UserProfile>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrophyRecord>()), 0)
    }

    @MainActor
    func testOnboardingAndAuthViewsInstantiateCleanly() async {
        let profile = UserProfile(hasCompletedOnboarding: false)
        let onboardingView = OnboardingFlowView(
            profile: profile,
            notificationClient: MockOnboardingNotificationClient(shouldGrant: true)
        ) {}
        let authView = AuthAccountView(profile: profile, showGuestOption: true)

        _ = onboardingView.body
        _ = authView.body
        XCTAssertFalse(profile.hasCompletedOnboarding)
    }
}
