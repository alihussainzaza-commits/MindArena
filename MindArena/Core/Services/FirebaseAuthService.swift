//
//  FirebaseAuthService.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 11/12/2026.
//

import Foundation
import FirebaseAuth
import FirebaseFirestore

// The real auth service. Accounts live in Firebase Auth and the profile
// (name, role, xp) lives in the users collection in Firestore.
final class FirebaseAuthService: AuthServiceProtocol {
    // Looked up when used, because Firebase is configured after the app starts.
    private var db: Firestore { Firestore.firestore() }

    // MARK: Sign in / sign up

    func signIn(email: String, password: String) async throws -> AppUser {
        let email = Self.cleanEmail(email)
        let uid: String
        do {
            uid = try await Auth.auth().signIn(withEmail: email, password: password).user.uid
        } catch {
            throw Self.map(error)
        }
        // The login worked, so a problem here is with the profile, not the password.
        do {
            return try await loadProfile(uid: uid, fallbackEmail: email)
        } catch {
            print("Profile load failed for \(uid): \(error)")
            try? Auth.auth().signOut()
            throw AuthError.other("You're signed in but your profile couldn't load: \(error.localizedDescription)")
        }
    }

    func signUp(displayName: String, email: String, password: String, role: UserRole, birthDate: Date) async throws -> AppUser {
        let name = displayName.trimmingCharacters(in: .whitespaces)
        let email = Self.cleanEmail(email)
        guard (2...30).contains(name.count) else { throw AuthError.invalidDisplayName }
        guard password.count >= 8 else { throw AuthError.weakPassword }
        guard AgeRule.isOldEnough(birthDate) else { throw AuthError.tooYoung }

        let uid: String
        do {
            uid = try await Auth.auth().createUser(withEmail: email, password: password).user.uid
        } catch {
            throw Self.map(error)
        }

        // Admin can't be picked at sign up. Creators and hosts start as a
        // player until an admin approves the request.
        let pending: UserRole? = role.requiresApproval ? role : nil
        let user = AppUser(
            id: uid, displayName: name, email: email, role: .player,
            pendingRoleRequest: pending,
            prefs: UserPrefs(ageRange: AgeRange(age: AgeRule.age(bornOn: birthDate)))
        )
        let batch = db.batch()
        batch.setData(Self.encode(user), forDocument: db.collection("users").document(uid))
        batch.setData(Self.encodePrivate(birthDate), forDocument: privateRef(uid))
        do {
            try await batch.commit()
        } catch {
            // Without a profile the login is removed too. Otherwise the email is taken when they
            // try again, and the next launch would sign them in without a date of birth.
            try? await Auth.auth().currentUser?.delete()
            throw error
        }
        if let pending {
            try await saveRoleRequest(pending, for: user)
        }
        return user
    }

    func signInGuest(roomCode: String, nickname: String) async throws -> AppUser {
        // Room codes are 6 letters or numbers, e.g. MIND42.
        let code = roomCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard code.count == 6, code.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else {
            throw AuthError.roomNotFound
        }
        let name = nickname.trimmingCharacters(in: .whitespaces)
        let uid: String
        do {
            uid = try await Auth.auth().signInAnonymously().user.uid
        } catch {
            throw Self.map(error)
        }
        // Rooms can only be read when signed in, so check the code after the
        // anonymous login and remove that login again if the room can't be joined.
        do {
            _ = try await FirestoreRoomService().room(withCode: code)
        } catch {
            try? await Auth.auth().currentUser?.delete()
            switch error as? RoomJoinError {
            case .full: throw AuthError.roomFull
            case .alreadyStarted: throw AuthError.roomStarted
            case .closed, .removed: throw AuthError.roomClosed
            default: throw AuthError.roomNotFound
            }
        }
        let user = AppUser(
            id: uid, displayName: name.isEmpty ? "Guest" : name, email: "",
            role: .guest, isGuest: true
        )
        try await db.collection("users").document(uid).setData(Self.encode(user))
        return user
    }

    func sendPasswordReset(email: String) async throws {
        // Errors are ignored so the screen looks the same for unknown emails.
        try? await Auth.auth().sendPasswordReset(withEmail: Self.cleanEmail(email))
    }

    func requestRole(_ role: UserRole, for user: AppUser) async throws -> AppUser {
        try await saveRoleRequest(role, for: user)
        try await db.collection("users").document(user.id)
            .updateData(["pendingRoleRequest": role.rawValue])
        var updated = user
        updated.pendingRoleRequest = role
        return updated
    }

    func restoreSession() async -> AppUser? {
        guard let current = Auth.auth().currentUser else { return nil }
        return try? await loadProfile(uid: current.uid, fallbackEmail: current.email ?? "")
    }

    // Saves the parts of the profile the user can edit. Role and xp are
    // left out so they can't be changed from here.
    func saveProfile(_ user: AppUser) async throws {
        try await db.collection("users").document(user.id).updateData([
            "displayName": user.displayName,
            "prefs": Self.encodePrefs(user.prefs)
        ])
    }

    // Firebase emails a link to the new address. The email only changes
    // once that link is opened.
    func requestEmailChange(to email: String) async throws {
        guard let current = Auth.auth().currentUser else { throw AuthError.invalidCredentials }
        do {
            try await current.sendEmailVerification(beforeUpdatingEmail: Self.cleanEmail(email))
        } catch {
            throw Self.map(error)
        }
    }

    func changePassword(current: String, new: String) async throws {
        guard new.count >= 8 else { throw AuthError.weakPassword }
        let user = try await reauthenticate(password: current)
        do {
            try await user.updatePassword(to: new)
        } catch {
            throw Self.map(error)
        }
    }

    // The profile goes first while we are still signed in, then the login.
    // Old standings keep only the uid, so they show "Deleted player".
    func deleteAccount(password: String) async throws {
        let user = try await reauthenticate(password: password)
        let batch = db.batch()
        batch.deleteDocument(privateRef(user.uid))
        batch.deleteDocument(db.collection("users").document(user.uid))
        try await batch.commit()
        do {
            try await user.delete()
        } catch {
            throw Self.map(error)
        }
    }

    // Turns the guest's anonymous login into a normal account. The uid stays
    // the same, so anything saved during the match is kept.
    func upgradeGuest(displayName: String, email: String, password: String, birthDate: Date) async throws -> AppUser {
        let name = displayName.trimmingCharacters(in: .whitespaces)
        guard (2...30).contains(name.count) else { throw AuthError.invalidDisplayName }
        guard password.count >= 8 else { throw AuthError.weakPassword }
        guard AgeRule.isOldEnough(birthDate) else { throw AuthError.tooYoung }
        guard let current = Auth.auth().currentUser else { throw AuthError.invalidCredentials }
        if current.isAnonymous {
            do {
                let credential = EmailAuthProvider.credential(withEmail: Self.cleanEmail(email), password: password)
                try await current.link(with: credential)
            } catch {
                throw Self.map(error)
            }
        } else if current.email != Self.cleanEmail(email) {
            // Already linked means an earlier try stopped before the profile was saved,
            // so with the same email it carries on from there.
            throw AuthError.invalidCredentials
        }
        let batch = db.batch()
        batch.updateData([
            "displayName": name,
            "email": Self.cleanEmail(email),
            "role": UserRole.player.rawValue,
            "isGuest": false,
            "prefs.ageRange": AgeRange(age: AgeRule.age(bornOn: birthDate)).rawValue
        ], forDocument: db.collection("users").document(current.uid))
        batch.setData(Self.encodePrivate(birthDate), forDocument: privateRef(current.uid))
        try await batch.commit()
        return try await loadProfile(uid: current.uid, fallbackEmail: email)
    }

    func signOut() async {
        try? Auth.auth().signOut()
    }

    // Cached copies are skipped because they can hold an old role.
    func roleUpdates(for uid: String) -> AsyncStream<RoleUpdate> {
        AsyncStream { continuation in
            let listener = db.collection("users").document(uid).addSnapshotListener { snapshot, _ in
                guard let snapshot, !snapshot.metadata.isFromCache, let data = snapshot.data(),
                      let role = (data["role"] as? String).flatMap(UserRole.init) else { return }
                let pending = (data["pendingRoleRequest"] as? String).flatMap(UserRole.init)
                continuation.yield(RoleUpdate(role: role, pending: pending))
            }
            continuation.onTermination = { _ in listener.remove() }
        }
    }

    // MARK: Helpers

    // Other players can read the profile, so the date of birth has its own doc
    // that only its owner can read.
    private func privateRef(_ uid: String) -> DocumentReference {
        db.collection("users").document(uid).collection("private").document("account")
    }

    private static func encodePrivate(_ birthDate: Date) -> [String: Any] {
        ["birthDate": Timestamp(date: AgeRule.savedDate(birthDate))]
    }

    // Firebase asks for the password again before sensitive changes.
    private func reauthenticate(password: String) async throws -> User {
        guard let user = Auth.auth().currentUser, let email = user.email else {
            throw AuthError.invalidCredentials
        }
        do {
            let credential = EmailAuthProvider.credential(withEmail: email, password: password)
            try await user.reauthenticate(with: credential)
            return user
        } catch {
            // Only a wrong password says so. Being offline has its own message.
            let reason = Self.map(error)
            throw reason == .invalidCredentials ? .wrongPassword : reason
        }
    }

    // Name and email are copied in so the admin list doesn't need extra reads.
    private func saveRoleRequest(_ role: UserRole, for user: AppUser) async throws {
        try await db.collection("roleRequests").addDocument(data: [
            "uid": user.id,
            "displayName": user.displayName,
            "email": user.email,
            "requestedRole": role.rawValue,
            "status": "pending",
            "createdAt": FieldValue.serverTimestamp()
        ])
    }

    private func loadProfile(uid: String, fallbackEmail: String) async throws -> AppUser {
        let snapshot = try await db.collection("users").document(uid).getDocument()
        if let data = snapshot.data(), var user = Self.decode(data, id: uid) {
            // After a verified email change, Auth has the new email first.
            if !fallbackEmail.isEmpty, user.email != fallbackEmail {
                user.email = fallbackEmail
                try? await db.collection("users").document(uid).updateData(["email": fallbackEmail])
            }
            return user
        }
        // Account exists in Auth but has no profile yet, so make a basic one.
        // If a profile exists but is incomplete we leave it alone.
        let name = fallbackEmail.split(separator: "@").first.map(String.init) ?? "Player"
        let user = AppUser(id: uid, displayName: name, email: fallbackEmail, role: .player)
        if !snapshot.exists {
            try await db.collection("users").document(uid).setData(Self.encode(user))
        }
        return user
    }

    // The Arabic keyboard adds a hidden direction mark to the email, so the
    // same email could be saved two different ways. Remove those and spaces.
    static func cleanEmail(_ email: String) -> String {
        let scalars = email.unicodeScalars.filter { $0.properties.generalCategory != .format }
        return String(String.UnicodeScalarView(scalars))
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
    }

    // Turns Firebase errors into the messages our screens already use.
    static func map(_ error: Error) -> AuthError {
        let nsError = error as NSError
        print("Firebase auth error \(nsError.code): \(nsError.localizedDescription)")
        switch AuthErrorCode(rawValue: nsError.code) {
        case .emailAlreadyInUse: return .duplicateEmail
        case .weakPassword: return .weakPassword
        case .wrongPassword, .invalidCredential, .userNotFound: return .invalidCredentials
        case .invalidEmail: return .invalidEmail
        case .networkError: return .other("No connection to the server. Check your internet and try again.")
        case .tooManyRequests: return .other("Too many tries. Wait a minute and try again.")
        case .userDisabled: return .other("This account has been disabled.")
        default: return .other(nsError.localizedDescription)
        }
    }

    // MARK: Profile <-> Firestore

    private static func encode(_ user: AppUser) -> [String: Any] {
        var data: [String: Any] = [
            "displayName": user.displayName,
            "email": user.email,
            "role": user.role.rawValue,
            "isGuest": user.isGuest,
            "level": user.level,
            "totalXP": user.totalXP,
            "weeklyXP": user.weeklyXP,
            "categoryXP": user.categoryXP,
            "prefs": encodePrefs(user.prefs),
            "createdAt": FieldValue.serverTimestamp()
        ]
        if let pending = user.pendingRoleRequest {
            data["pendingRoleRequest"] = pending.rawValue
        }
        return data
    }

    private static func encodePrefs(_ prefs: UserPrefs) -> [String: Any] {
        [
            "ageRange": prefs.ageRange.rawValue,
            "reducedMotion": prefs.reducedMotion,
            "soundOn": prefs.soundOn,
            "textSize": prefs.textSize.rawValue,
            "avatarColor": prefs.avatarColor?.rawValue ?? ""
        ]
    }

    private static func decode(_ data: [String: Any], id: String) -> AppUser? {
        guard let name = data["displayName"] as? String,
              let roleRaw = data["role"] as? String,
              let role = UserRole(rawValue: roleRaw) else { return nil }

        var user = AppUser(
            id: id, displayName: name, email: data["email"] as? String ?? "", role: role,
            isGuest: data["isGuest"] as? Bool ?? false
        )
        user.pendingRoleRequest = (data["pendingRoleRequest"] as? String).flatMap(UserRole.init)
        user.totalXP = data["totalXP"] as? Int ?? 0
        // Worked out from the xp, so the level can't be different from it.
        user.level = LevelSystem.level(for: user.totalXP)
        user.weeklyXP = data["weeklyXP"] as? Int ?? 0
        user.categoryXP = data["categoryXP"] as? [String: Int] ?? [:]
        if let prefs = data["prefs"] as? [String: Any] {
            user.prefs.ageRange = (prefs["ageRange"] as? String).flatMap(AgeRange.init) ?? .a18to24
            user.prefs.reducedMotion = prefs["reducedMotion"] as? Bool ?? false
            user.prefs.soundOn = prefs["soundOn"] as? Bool ?? true
            user.prefs.textSize = (prefs["textSize"] as? String).flatMap(TextSizePref.init) ?? .medium
            user.prefs.avatarColor = (prefs["avatarColor"] as? String).flatMap(CategoryToken.init)
        }
        return user
    }
}
