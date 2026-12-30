//
//  SessionTests.swift
//  MindArenaTests
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import Foundation
import SwiftUI
import Testing
@testable import MindArena

// A fake login that remembers the user and can send role changes.
private final class FakeAuth: AuthServiceProtocol, @unchecked Sendable {
    var saved: AppUser?
    let updates = AsyncStream<RoleUpdate>.makeStream()

    init(saved: AppUser? = nil) { self.saved = saved }

    func signIn(email: String, password: String) async throws -> AppUser { try #require(saved) }
    func signUp(displayName: String, email: String, password: String, role: UserRole, birthDate: Date) async throws -> AppUser {
        try #require(saved)
    }
    func signInGuest(roomCode: String, nickname: String) async throws -> AppUser {
        let guest = AppUser(id: "guest1", displayName: nickname, email: "", role: .guest, isGuest: true)
        saved = guest
        return guest
    }
    func sendPasswordReset(email: String) async throws {}
    func requestRole(_ role: UserRole, for user: AppUser) async throws -> AppUser { user }
    func restoreSession() async -> AppUser? { saved }
    func saveProfile(_ user: AppUser) async throws {}
    func requestEmailChange(to email: String) async throws {}
    func changePassword(current: String, new: String) async throws {}
    func deleteAccount(password: String) async throws {}
    func upgradeGuest(displayName: String, email: String, password: String, birthDate: Date) async throws -> AppUser {
        let player = AppUser(id: "guest1", displayName: displayName, email: email, role: .player)
        saved = player
        return player
    }
    func signOut() async {}
    func roleUpdates(for uid: String) -> AsyncStream<RoleUpdate> { updates.stream }
}

@MainActor
struct SessionTests {
    // Every test gets its own empty settings.
    private let defaults = UserDefaults(suiteName: "SessionTests-\(UUID().uuidString)")!

    private func user(_ role: UserRole) -> AppUser {
        AppUser(id: "u1", displayName: "Test", email: "t@test.com", role: role)
    }

    // Waits for the listener task to handle an update.
    private func wait(until done: () -> Bool) async {
        for _ in 0..<100 where !done() { try? await Task.sleep(for: .milliseconds(10)) }
    }

    // MARK: Guests

    @Test func guestReopensTheSameRoom() async {
        let auth = FakeAuth()
        await SessionStore(auth: auth, defaults: defaults).signInGuest(roomCode: "mind42", nickname: "Sam")

        let reopened = SessionStore(auth: auth, defaults: defaults)
        await reopened.bootstrap()
        #expect(reopened.guestRoomCode == "MIND42")
    }

    @Test func anotherAccountDoesNotOpenTheGuestRoom() async {
        let auth = FakeAuth()
        await SessionStore(auth: auth, defaults: defaults).signInGuest(roomCode: "MIND42", nickname: "Sam")

        let other = SessionStore(auth: FakeAuth(saved: user(.player)), defaults: defaults)
        await other.bootstrap()
        #expect(other.guestRoomCode == nil)
    }

    @Test func makingAnAccountKeepsTheRoomOpen() async {
        let session = SessionStore(auth: FakeAuth(), defaults: defaults)
        await session.signInGuest(roomCode: "MIND42", nickname: "Sam")
        let worked = await session.upgradeGuest(displayName: "Sam", email: "s@test.com", password: "password", birthDate: .distantPast)

        #expect(worked)
        #expect(session.role == .player)
        #expect(session.guestRoomCode == "MIND42")

        session.leaveGuestRoom()
        #expect(session.guestRoomCode == nil)
        #expect(session.phase == .signedIn)
    }

    @Test func leavingAsAGuestSignsOut() async {
        let session = SessionStore(auth: FakeAuth(), defaults: defaults)
        await session.signInGuest(roomCode: "MIND42", nickname: "Sam")
        session.leaveGuestRoom()
        #expect(session.phase == .signedOut)
        #expect(session.guestRoomCode == nil)
    }

    // MARK: Roles

    @Test func approvedRoleWaitsForThePlayer() async {
        let auth = FakeAuth(saved: user(.player))
        let session = SessionStore(auth: auth, defaults: defaults)
        await session.signIn(email: "", password: "")
        auth.updates.continuation.yield(RoleUpdate(role: .challengeHost, pending: nil))
        await wait { session.grantedRole != nil }

        #expect(session.role == .player)
        session.openGrantedRole()
        #expect(session.role == .challengeHost)
        #expect(session.grantedRole == nil)
    }

    @Test func removedRoleClosesTheDashboard() async {
        let auth = FakeAuth(saved: user(.admin))
        let session = SessionStore(auth: auth, defaults: defaults)
        await session.signIn(email: "", password: "")
        auth.updates.continuation.yield(RoleUpdate(role: .player, pending: nil))
        await wait { session.role == .player }
        #expect(session.role == .player)
    }

    // MARK: Settings

    @Test func signingInBringsTheUsersSettings() async {
        var person = user(.player)
        person.prefs.textSize = .large
        person.prefs.soundOn = false
        await SessionStore(auth: FakeAuth(saved: person), defaults: defaults).signIn(email: "", password: "")
        #expect(defaults.string(forKey: AppPreferences.textSize) == "Large")
        #expect(defaults.bool(forKey: AppPreferences.soundOn) == false)
    }

    @Test func textSizeMovesFromTheSystemSize() {
        #expect(TextSizePref.medium.applied(to: .xLarge) == .xLarge)
        #expect(TextSizePref.large.applied(to: .large) > .large)
        #expect(TextSizePref.small.applied(to: .large) < .large)
        #expect(TextSizePref.small.applied(to: .xSmall) == .xSmall)
        #expect(TextSizePref.large.applied(to: .accessibility5) == .accessibility5)
    }

    // MARK: New players

    @Test func onlyNewPlayersAreWelcomed() async {
        let auth = FakeAuth(saved: user(.player))
        let store = SessionStore(auth: auth, defaults: defaults)
        await store.signIn(email: "t@test.com", password: "12345678")
        #expect(!store.isNewPlayer)
        await store.signUp(displayName: "Test", email: "t@test.com", password: "12345678", role: .player, birthDate: .distantPast)
        #expect(store.isNewPlayer)
        store.finishWelcome()
        #expect(!store.isNewPlayer)
    }
}
