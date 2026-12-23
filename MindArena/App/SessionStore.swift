//
//  SessionStore.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Holds the current sign-in state and user for the whole app. Views read this
// from the environment to know who is signed in and what their role is.
@MainActor
@Observable
final class SessionStore {
    enum Phase: Equatable {
        case launching
        case signedOut
        case signedIn
    }

    private(set) var phase: Phase = .launching
    private(set) var currentUser: AppUser?

    // Set when a sign in / sign up fails, so the screen can show the message.
    var authErrorMessage: String?

    // Set after signing up as a creator or host so we can show the
    // "request sent" screen once. The UI clears it when it's dismissed.
    var justRequestedRole: UserRole?

    // The room a guest joined with, so the guest home can open its lobby.
    private(set) var guestRoomCode: String?

    private let auth: AuthServiceProtocol

    init(auth: AuthServiceProtocol? = nil) {
        self.auth = auth ?? MockAuthService()
    }

    var role: UserRole { currentUser?.role ?? .guest }

    // Runs once on the splash screen to decide where to go first.
    func bootstrap() async {
        try? await Task.sleep(for: .milliseconds(900))
        guard phase == .launching else { return }
        // If Firebase still has a saved login, go straight in.
        if let user = await auth.restoreSession() {
            setSignedIn(user)
        } else {
            phase = .signedOut
        }
    }

    // MARK: Actions

    func signIn(email: String, password: String) async {
        await run {
            let user = try await self.auth.signIn(email: email, password: password)
            self.setSignedIn(user)
        }
    }

    func signUp(displayName: String, email: String, password: String, role: UserRole) async {
        await run {
            let user = try await self.auth.signUp(
                displayName: displayName, email: email, password: password, role: role
            )
            self.setSignedIn(user)
            if role.requiresApproval {
                self.justRequestedRole = role
            }
        }
    }

    func signInGuest(roomCode: String, nickname: String) async {
        await run {
            let user = try await self.auth.signInGuest(roomCode: roomCode, nickname: nickname)
            self.guestRoomCode = roomCode.uppercased()
            self.setSignedIn(user)
        }
    }

    func sendPasswordReset(email: String) async throws {
        try await auth.sendPasswordReset(email: email)
    }

    func requestRole(_ role: UserRole) async {
        guard let user = currentUser else { return }
        await run {
            let updated = try await self.auth.requestRole(role, for: user)
            self.currentUser = updated
            self.justRequestedRole = role
        }
    }

    func signOut() {
        Task { await auth.signOut() }
        currentUser = nil
        justRequestedRole = nil
        guestRoomCode = nil
        phase = .signedOut
    }

    // Shows xp that was already saved in Firestore, without saving the profile again.
    func addXP(_ xp: Int) {
        guard var user = currentUser else { return }
        user.totalXP += xp
        user.level = LevelSystem.level(for: user.totalXP)
        currentUser = user
    }

    // Updates the current user, e.g. after editing the profile.
    // The weekly rank isn't saved on the profile, so it's worked out from the leaderboard.
    // 0 means not ranked this week.
    func refreshWeeklyRank() async {
        guard let user = currentUser, user.role != .guest else { return }
        let mine = await FirestoreQuizService().myRanking(scope: .weekly, category: nil)
        currentUser?.weeklyRank = mine.xp > 0 ? mine.rank : 0
    }

    func updateProfile(_ transform: (inout AppUser) -> Void) {
        guard var user = currentUser else { return }
        transform(&user)
        currentUser = user
        let saved = user
        Task { try? await auth.saveProfile(saved) }
    }

    // Returns true when it worked, otherwise the message is in authErrorMessage.
    func changePassword(current: String, new: String) async -> Bool {
        await attempt { try await self.auth.changePassword(current: current, new: new) }
    }

    // Deletes the account. The screen shows "Account deleted" and then calls
    // finishDeletion() to go back to the welcome screen.
    func deleteAccount(password: String) async -> Bool {
        await attempt { try await self.auth.deleteAccount(password: password) }
    }

    func finishDeletion() {
        currentUser = nil
        justRequestedRole = nil
        phase = .signedOut
    }

    // A guest keeps playing as a normal player after making an account.
    func upgradeGuest(displayName: String, email: String, password: String) async -> Bool {
        await attempt {
            let user = try await self.auth.upgradeGuest(
                displayName: displayName, email: email, password: password
            )
            self.setSignedIn(user)
        }
    }

    // Sends a verification link to the new email. Returns false if it failed.
    func requestEmailChange(to email: String) async -> Bool {
        do {
            authErrorMessage = nil
            try await auth.requestEmailChange(to: email)
            return true
        } catch {
            authErrorMessage = error.localizedDescription
            return false
        }
    }

    // Used by the SwiftUI previews to start already signed in.
    func debugSignIn(as persona: AppUser) {
        setSignedIn(persona)
    }

    // MARK: Helpers

    private func setSignedIn(_ user: AppUser) {
        currentUser = user
        authErrorMessage = nil
        phase = .signedIn
    }

    private func attempt(_ action: @escaping () async throws -> Void) async -> Bool {
        await run(action)
        return authErrorMessage == nil
    }

    // Runs an action and turns any error into a message for the UI.
    private func run(_ action: @escaping () async throws -> Void) async {
        do {
            authErrorMessage = nil
            try await action()
        } catch {
            authErrorMessage = error.localizedDescription
        }
    }
}
