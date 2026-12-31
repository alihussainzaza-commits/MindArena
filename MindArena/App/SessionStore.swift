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

    // Set after applying to be a creator or host so we can show the
    // "request sent" screen once. The UI clears it when it's dismissed.
    var justRequestedRole: UserRole?

    // The room a guest joined with. While it's set the app shows that room's lobby,
    // also after the guest makes an account, so they aren't thrown out of the game.
    private(set) var guestRoomCode: String?

    // A new role an admin approved while the app is open. The home screen offers
    // to open the new dashboard, so a match isn't closed suddenly.
    private(set) var grantedRole: UserRole?

    // The level the player just reached. The screens show it until it's closed.
    private(set) var newLevel: LevelReward?

    // True right after making an account, so Atlas can welcome the new player once.
    private(set) var isNewPlayer = false

    private let auth: AuthServiceProtocol
    private let defaults: UserDefaults
    private var roleTask: Task<Void, Never>?

    init(auth: AuthServiceProtocol? = nil, defaults: UserDefaults = .standard) {
        self.auth = auth ?? MockAuthService()
        self.defaults = defaults
    }

    var role: UserRole { currentUser?.role ?? .guest }

    // Runs once behind the splash screen to decide where to go first.
    func bootstrap() async {
        guard phase == .launching else { return }
        // If Firebase still has a saved login, go straight in.
        if let user = await auth.restoreSession() {
            guestRoomCode = savedRoomCode(for: user.id)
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

    // Everyone starts as a player. Other roles are requested from the profile.
    func signUp(displayName: String, email: String, password: String, birthDate: Date) async {
        await run {
            let user = try await self.auth.signUp(
                displayName: displayName, email: email, password: password,
                birthDate: birthDate
            )
            self.setSignedIn(user)
            self.isNewPlayer = true
        }
    }

    func signInGuest(roomCode: String, nickname: String) async {
        await run {
            let user = try await self.auth.signInGuest(roomCode: roomCode, nickname: nickname)
            self.saveRoomCode(roomCode.uppercased(), for: user.id)
            self.setSignedIn(user)
        }
    }

    func sendPasswordReset(email: String) async throws {
        try await auth.sendPasswordReset(email: email)
    }

    func requestRole(_ role: UserRole) async {
        // Only players can apply, with one request at a time.
        guard let user = currentUser, user.role == .player, user.pendingRoleRequest == nil,
              role.requiresApproval else { return }
        await run {
            let updated = try await self.auth.requestRole(role, for: user)
            self.currentUser = updated
            self.justRequestedRole = role
        }
    }

    func signOut() {
        Task { await auth.signOut() }
        clearSession()
    }

    // Guests only have an account for one room, so leaving it signs them out.
    // Someone who made an account in the lobby goes to their home screen.
    func leaveGuestRoom() {
        if role == .guest {
            signOut()
        } else {
            clearRoomCode()
        }
    }

    // Switches to the dashboard of the role the admin just approved.
    func openGrantedRole() {
        guard let grantedRole else { return }
        currentUser?.role = grantedRole
        self.grantedRole = nil
    }

    // Shows xp that was already saved in Firestore, without saving the profile again.
    func addXP(_ xp: Int) {
        guard var user = currentUser else { return }
        user.totalXP += xp
        user.level = LevelSystem.level(for: user.totalXP)
        if user.level > (currentUser?.level ?? user.level) {
            newLevel = LevelSystem.reward(forLevel: user.level)
        }
        currentUser = user
    }

    func closeNewLevel() { newLevel = nil }

    func finishWelcome() { isNewPlayer = false }

    // The weekly rank isn't saved on the profile, so it's worked out from the leaderboard.
    // 0 means not ranked this week.
    func refreshWeeklyRank() async {
        guard let user = currentUser, user.role != .guest else { return }
        let mine = await FirestoreQuizService().myRanking(scope: .weekly, category: nil)
        currentUser?.weeklyRank = mine.xp > 0 ? mine.rank : 0
    }

    // Updates the current user, e.g. after editing the profile.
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
        clearSession()
    }

    // A guest keeps playing as a normal player after making an account.
    func upgradeGuest(displayName: String, email: String, password: String, birthDate: Date) async -> Bool {
        await attempt {
            let user = try await self.auth.upgradeGuest(
                displayName: displayName, email: email, password: password, birthDate: birthDate
            )
            self.setSignedIn(user)
            self.isNewPlayer = true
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
        AppPreferences.save(user.prefs, to: defaults)
        watchRole(of: user.id)
    }

    private func clearSession() {
        roleTask?.cancel()
        roleTask = nil
        currentUser = nil
        justRequestedRole = nil
        grantedRole = nil
        newLevel = nil
        isNewPlayer = false
        clearRoomCode()
        phase = .signedOut
    }

    // MARK: Role changes

    // Listens to the role in Firestore, because an admin can change it at any time.
    private func watchRole(of uid: String) {
        roleTask?.cancel()
        let updates = auth.roleUpdates(for: uid)
        roleTask = Task { [weak self] in
            for await update in updates {
                guard !Task.isCancelled else { return }
                self?.apply(update)
            }
        }
    }

    private func apply(_ update: RoleUpdate) {
        // A guest only changes role by making an account, which upgradeGuest handles.
        guard let user = currentUser, user.role != .guest else { return }
        if user.pendingRoleRequest != update.pending {
            currentUser?.pendingRoleRequest = update.pending
        }
        if update.role == user.role {
            grantedRole = nil
        } else if user.role == .player {
            grantedRole = update.role
        } else {
            // The role was taken away, so the old dashboard closes straight away.
            grantedRole = nil
            currentUser?.role = update.role
        }
    }

    // MARK: Guest room

    // Saved with the uid so another account on this phone doesn't open the room.
    private enum RoomKey {
        static let code = "guest.roomCode"
        static let uid = "guest.uid"
    }

    private func savedRoomCode(for uid: String) -> String? {
        guard defaults.string(forKey: RoomKey.uid) == uid else { return nil }
        return defaults.string(forKey: RoomKey.code)
    }

    private func saveRoomCode(_ code: String, for uid: String) {
        guestRoomCode = code
        defaults.set(code, forKey: RoomKey.code)
        defaults.set(uid, forKey: RoomKey.uid)
    }

    private func clearRoomCode() {
        guestRoomCode = nil
        defaults.removeObject(forKey: RoomKey.code)
        defaults.removeObject(forKey: RoomKey.uid)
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
