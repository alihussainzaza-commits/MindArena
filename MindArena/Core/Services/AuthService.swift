//
//  AuthService.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import Foundation

// Errors we can show the user during sign in / sign up / joining a room.
enum AuthError: LocalizedError, Equatable {
    case invalidCredentials
    case invalidEmail
    case duplicateEmail
    case weakPassword
    case invalidDisplayName
    case tooYoung
    case roomNotFound
    case roomFull
    case roomStarted
    case roomClosed
    case wrongPassword
    // Anything else Firebase sends back, shown as it is so we can see what went wrong.
    case other(String)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials: "That email or password doesn't match. Try again."
        case .invalidEmail: "Check the email address. It should look like you@example.com."
        case .duplicateEmail: "An account with this email already exists."
        case .weakPassword: "Your password must be at least 8 characters."
        case .invalidDisplayName: "Your display name must be 2–30 characters."
        case .tooYoung: "You must be \(AgeRule.minimumAge) or older to use MindArena."
        case .roomNotFound: "We couldn't find a room with that code."
        case .roomFull: "That room is full. Please wait and try again."
        case .roomStarted: "That game has already started."
        case .roomClosed: "That room is closed. Ask the host for a new code."
        case .wrongPassword: "That password isn't right. Try again."
        case .other(let message): message
        }
    }
}

// The role saved on the user's profile, and any request still waiting.
struct RoleUpdate: Equatable, Sendable {
    let role: UserRole
    let pending: UserRole?
}

// Everything to do with signing in and out. The app talks to this, not to
// Firebase directly, so we can swap the real version in later.
protocol AuthServiceProtocol: Sendable {
    func signIn(email: String, password: String) async throws -> AppUser
    func signUp(displayName: String, email: String, password: String, role: UserRole, birthDate: Date) async throws -> AppUser
    func signInGuest(roomCode: String, nickname: String) async throws -> AppUser
    func sendPasswordReset(email: String) async throws
    func requestRole(_ role: UserRole, for user: AppUser) async throws -> AppUser
    func restoreSession() async -> AppUser?
    func saveProfile(_ user: AppUser) async throws
    func requestEmailChange(to email: String) async throws
    func changePassword(current: String, new: String) async throws
    func deleteAccount(password: String) async throws
    func upgradeGuest(displayName: String, email: String, password: String, birthDate: Date) async throws -> AppUser
    func signOut() async
    // Sends the role every time it changes on the server.
    func roleUpdates(for uid: String) -> AsyncStream<RoleUpdate>
}

// Reads the categories and their quizzes.
protocol CatalogServiceProtocol: Sendable {
    func categories() async -> [Category]
    func quizzes(for category: CategoryToken) async -> [QuizSummary]
}

// MARK: - Test versions

// A fake auth service that checks the input and returns sample accounts.
struct MockAuthService: AuthServiceProtocol {
    func signIn(email: String, password: String) async throws -> AppUser {
        try await Task.sleep(for: .milliseconds(300))
        guard password.count >= 8 else { throw AuthError.invalidCredentials }
        // If the email matches one of our sample accounts, sign in as that one.
        if let match = SeedData.allPersonas.first(where: {
            $0.email.caseInsensitiveCompare(email) == .orderedSame
        }) {
            return match
        }
        return SeedData.player
    }

    func signUp(displayName: String, email: String, password: String, role: UserRole, birthDate: Date) async throws -> AppUser {
        try await Task.sleep(for: .milliseconds(300))
        guard (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count) else {
            throw AuthError.invalidDisplayName
        }
        guard AgeRule.isOldEnough(birthDate) else { throw AuthError.tooYoung }
        guard password.count >= 8 else { throw AuthError.weakPassword }
        guard email.contains("@"), !email.hasPrefix("taken@") else { throw AuthError.duplicateEmail }

        // Creators and hosts start as a normal player with a request waiting.
        let grantedRole: UserRole = role.requiresApproval ? .player : role
        return AppUser(
            id: UUID().uuidString,
            displayName: displayName,
            email: email,
            role: grantedRole,
            pendingRoleRequest: role.requiresApproval ? role : nil,
            level: 1, totalXP: 0, weeklyXP: 0, weeklyRank: 0,
            prefs: UserPrefs(ageRange: AgeRange(age: AgeRule.age(bornOn: birthDate)))
        )
    }

    func signInGuest(roomCode: String, nickname: String) async throws -> AppUser {
        try await Task.sleep(for: .milliseconds(300))
        let code = roomCode.uppercased()
        guard code.count == 6 else { throw AuthError.roomNotFound }
        guard code != "FULLLL" else { throw AuthError.roomFull }
        return AppUser(
            id: UUID().uuidString,
            displayName: nickname.isEmpty ? "Guest" : nickname,
            email: "",
            role: .guest,
            isGuest: true
        )
    }

    func sendPasswordReset(email: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        // We always show the same message afterwards, even if the email isn't
        // registered, so no one can tell which emails have accounts.
    }

    func requestRole(_ role: UserRole, for user: AppUser) async throws -> AppUser {
        try await Task.sleep(for: .milliseconds(300))
        var updated = user
        updated.pendingRoleRequest = role
        return updated
    }

    func restoreSession() async -> AppUser? { nil }

    func saveProfile(_ user: AppUser) async throws {}

    func requestEmailChange(to email: String) async throws {}

    func changePassword(current: String, new: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        guard current.count >= 8 else { throw AuthError.wrongPassword }
        guard new.count >= 8 else { throw AuthError.weakPassword }
    }

    func deleteAccount(password: String) async throws {
        try await Task.sleep(for: .milliseconds(300))
        guard password.count >= 8 else { throw AuthError.wrongPassword }
    }

    func upgradeGuest(displayName: String, email: String, password: String, birthDate: Date) async throws -> AppUser {
        try await Task.sleep(for: .milliseconds(300))
        guard password.count >= 8 else { throw AuthError.weakPassword }
        guard AgeRule.isOldEnough(birthDate) else { throw AuthError.tooYoung }
        return AppUser(id: UUID().uuidString, displayName: displayName, email: email, role: .player,
                       prefs: UserPrefs(ageRange: AgeRange(age: AgeRule.age(bornOn: birthDate))))
    }

    func signOut() async {}

    func roleUpdates(for uid: String) -> AsyncStream<RoleUpdate> {
        AsyncStream { $0.finish() }
    }
}

// Returns the sample categories and quizzes.
struct MockCatalogService: CatalogServiceProtocol {
    func categories() async -> [Category] {
        SeedData.categories.filter(\.isActive)
    }

    func quizzes(for category: CategoryToken) async -> [QuizSummary] {
        SeedData.quizzes(for: category)
    }
}
