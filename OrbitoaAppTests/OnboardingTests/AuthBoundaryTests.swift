import AuthenticationServices
import Foundation
import SwiftData
import XCTest

@testable import OrbitoaApp

final class AuthBoundaryTests: XCTestCase {
    func testEmailValidatorExactLengthAndSyntaxBoundaries() {
        let messages = [
            AuthEmailValidationError.empty.message,
            AuthEmailValidationError.tooLong.message,
            AuthEmailValidationError.invalidFormat.message
        ]
        XCTAssertTrue(messages.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(Set(messages).count, 3)

        let local64 = String(repeating: "a", count: 64)
        let label63 = String(repeating: "b", count: 63)
        let label57 = String(repeating: "c", count: 57)
        let exact254 = "\(local64)@\(label63).\(label63).\(label57).com"
        XCTAssertEqual(exact254.count, 254)
        XCTAssertEqual(AuthEmailValidator.validate(exact254), .success(exact254))

        let exact255 = "\(local64)@\(label63).\(label63).\(label57)c.com"
        XCTAssertEqual(exact255.count, 255)
        XCTAssertEqual(AuthEmailValidator.validate(exact255), .failure(.tooLong))

        XCTAssertTrue(AuthEmailValidator.isValid("\(local64)@b.io"))
        XCTAssertFalse(AuthEmailValidator.isValid("\(local64)a@b.io"))
        XCTAssertTrue(AuthEmailValidator.isValid("u@\(label63).io"))
        XCTAssertFalse(AuthEmailValidator.isValid("u@\(label63)d.io"))

        let allowedSpecials = "a.!#$%&'*+/=?^_`{|}~-b@my-team.io"
        XCTAssertTrue(AuthEmailValidator.isValid(allowedSpecials))

        let invalidSamples = [
            "a@b@c.com",
            "a\tb@example.com",
            "a\nb@example.com",
            "a(b)@example.com",
            "üser@example.com",
            "user@exämple.com",
            "user@example.cøm",
            "user@example.12"
        ]
        for sample in invalidSamples {
            XCTAssertEqual(
                AuthEmailValidator.validate(sample),
                .failure(.invalidFormat),
                "Expected invalidFormat for \(sample)"
            )
        }
    }

    @MainActor
    func testEmailSignInPasswordBoundariesAndDisplayNameResolution() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile()
        context.insert(profile)
        try context.save()

        let vm = AuthViewModel()

        XCTAssertFalse(vm.signInWithEmail(email: "  ", password: "password1", profile: profile, context: context))
        XCTAssertEqual(vm.errorMessage, AuthEmailValidationError.empty.message)

        let shortPasswords = ["", "        ", "1234567", "  1234567  "]
        for badPass in shortPasswords {
            XCTAssertFalse(
                vm.signInWithEmail(email: "z@example.com", password: badPass, profile: profile, context: context)
            )
            XCTAssertFalse(profile.isAuthenticated)
            XCTAssertEqual(vm.errorMessage, "Password must be at least 8 characters.")
        }

        XCTAssertTrue(
            vm.signInWithEmail(email: "z@example.com", password: "12345678", profile: profile, context: context)
        )
        XCTAssertEqual(profile.displayName, "Z")
        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(vm.statusMessage, "Signed in as z@example.com.")

        profile.displayName = "Robin"
        vm.displayNameInput = "   "
        XCTAssertTrue(
            vm.signInWithEmail(email: "other@example.com", password: "12345678", profile: profile, context: context)
        )
        XCTAssertEqual(profile.displayName, "Robin")

        vm.displayNameInput = "  Kai Lin  "
        XCTAssertTrue(
            vm.signInWithEmail(email: "kai@example.com", password: "12345678", profile: profile, context: context)
        )
        XCTAssertEqual(profile.displayName, "Kai Lin")
    }

    @MainActor
    func testAppleCredentialEmptyIdentifierBlankFieldsAndCancelRecovery() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        let profile = UserProfile(displayName: "   ", email: "keep@orbitoa.app")
        context.insert(profile)
        try context.save()

        let vm = AuthViewModel()

        try vm.applyAppleCredential(
            userIdentifier: "   ",
            email: "new@icloud.com",
            fullName: nil,
            profile: profile,
            context: context
        )
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertEqual(profile.authProvider, "local")
        XCTAssertEqual(vm.errorMessage, "Missing Apple account identifier.")

        try vm.applyAppleCredential(
            userIdentifier: "apple-id-99",
            email: "  \n ",
            fullName: nil,
            profile: profile,
            context: context
        )
        XCTAssertTrue(profile.isAuthenticated)
        XCTAssertEqual(profile.authProvider, "apple")
        XCTAssertEqual(profile.email, "keep@orbitoa.app")
        XCTAssertEqual(profile.displayName, "Orbitoa Friend")
        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(vm.statusMessage, "Signed in with Apple.")

        var singleName = PersonNameComponents()
        singleName.givenName = "Aria"
        try vm.applyAppleCredential(
            userIdentifier: "apple-id-99",
            email: nil,
            fullName: singleName,
            profile: profile,
            context: context
        )
        XCTAssertEqual(profile.displayName, "Aria")

        vm.signInWithAppleResult(.failure(NSError(domain: "Auth", code: 1)))
        XCTAssertNotNil(vm.errorMessage)
        vm.signInWithAppleResult(.failure(ASAuthorizationError(.canceled)))
        XCTAssertNil(vm.errorMessage)
    }

    @MainActor
    func testSignOutPreservesDataWhileDeleteAccountWipesAllModels() async throws {
        let container = try OrbitoaModelContainerFactory.makeContainer(inMemory: true)
        let context = container.mainContext
        try OrbitoaSeedStore.seedIfNeeded(in: context)
        context.insert(FocusSessionRecord(taskTitle: "Deep Read", plannedMinutes: 25))
        context.insert(MoodReflection(mood: .calm, note: "Steady"))
        context.insert(
            CalendarConnection(
                provider: .appleEventKit,
                accountEmail: "a@b.io",
                calendarIdentifier: "id",
                calendarTitle: "Home"
            )
        )
        try context.save()

        let profile = try XCTUnwrap(try context.fetch(FetchDescriptor<UserProfile>()).first)
        profile.hasCompletedOnboarding = true
        profile.currentStreakDays = 4

        let vm = AuthViewModel()
        vm.displayNameInput = "Alex"
        XCTAssertTrue(
            vm.signInWithEmail(email: "alex@orbitoa.app", password: "password123", profile: profile, context: context)
        )
        vm.passwordInput = "typed"

        vm.signOut(profile: profile, context: context)
        XCTAssertFalse(profile.isAuthenticated)
        XCTAssertEqual(profile.authProvider, "local")
        XCTAssertEqual(profile.email, "")
        XCTAssertEqual(profile.displayName, "Orbitoa Friend")
        XCTAssertTrue(profile.hasCompletedOnboarding)
        XCTAssertEqual(profile.currentStreakDays, 4)
        XCTAssertTrue(vm.emailInput.isEmpty)
        XCTAssertTrue(vm.passwordInput.isEmpty)
        XCTAssertTrue(vm.displayNameInput.isEmpty)
        XCTAssertNil(vm.errorMessage)
        XCTAssertEqual(vm.statusMessage, "Signed out.")
        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<OrbitoaTask>()), 0)
        XCTAssertGreaterThan(try context.fetchCount(FetchDescriptor<TrophyRecord>()), 0)

        vm.emailInput = "stale@orbitoa.app"
        vm.passwordInput = "stale"
        vm.displayNameInput = "Stale"
        try vm.deleteAccount(profile: profile, context: context)

        XCTAssertFalse(profile.hasCompletedOnboarding)
        XCTAssertEqual(profile.currentStreakDays, 0)
        XCTAssertTrue(vm.emailInput.isEmpty)
        XCTAssertTrue(vm.passwordInput.isEmpty)
        XCTAssertTrue(vm.displayNameInput.isEmpty)
        XCTAssertEqual(vm.statusMessage, "Account and local data deleted.")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<FocusSessionRecord>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<MoodReflection>()), 0)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CalendarConnection>()), 0)
    }
}
