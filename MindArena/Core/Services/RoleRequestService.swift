//
//  RoleRequestService.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 11/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseFirestore

// A creator or host request waiting for an admin.
struct RoleRequest: Identifiable, Hashable {
    let id: String
    let uid: String
    let displayName: String
    let email: String
    let requestedRole: UserRole
}

// A user who already has admin access.
struct AdminMember: Identifiable, Hashable {
    let id: String
    let displayName: String
}

enum RoleRequestError: LocalizedError {
    case accountDeleted

    var errorDescription: String? { "This account was deleted. Decline the request to clear it." }
}

protocol RoleRequestServiceProtocol: Sendable {
    func pendingRequests() async throws -> [RoleRequest]
    func admins() async throws -> [AdminMember]
    func approve(_ request: RoleRequest, by admin: AppUser) async throws
    func decline(_ request: RoleRequest, by admin: AppUser) async throws
}

// MARK: - Test version

struct MockRoleRequestService: RoleRequestServiceProtocol {
    func pendingRequests() async throws -> [RoleRequest] {
        [
            RoleRequest(id: "req-1", uid: "nina", displayName: "Nina Park",
                        email: "nina.park@mindarena.app", requestedRole: .quizCreator),
            RoleRequest(id: "req-2", uid: "maya", displayName: "Maya Singh",
                        email: "maya.singh@mindarena.app", requestedRole: .challengeHost)
        ]
    }

    func admins() async throws -> [AdminMember] {
        [AdminMember(id: "taylor", displayName: "Taylor Brooks")]
    }

    func approve(_ request: RoleRequest, by admin: AppUser) async throws {}
    func decline(_ request: RoleRequest, by admin: AppUser) async throws {}
}

// MARK: - Firestore version

// Approving gives the user the new role. Both choices clear the pending
// request on the profile and are written to the audit log.
struct FirestoreRoleRequestService: RoleRequestServiceProtocol {
    private var db: Firestore { Firestore.firestore() }

    func pendingRequests() async throws -> [RoleRequest] {
        let snapshot = try await db.collection("roleRequests")
            .whereField("status", isEqualTo: "pending")
            .getDocuments()

        var requests: [RoleRequest] = []
        for doc in snapshot.documents {
            let data = doc.data()
            guard let uid = data["uid"] as? String,
                  let role = (data["requestedRole"] as? String).flatMap(UserRole.init) else { continue }
            var name = data["displayName"] as? String
            var email = data["email"] as? String
            // Older requests only saved the uid, so read the name from the profile.
            if name == nil {
                let user = try? await db.collection("users").document(uid).getDocument().data()
                name = user?["displayName"] as? String
                email = user?["email"] as? String
            }
            requests.append(RoleRequest(id: doc.documentID, uid: uid,
                                        displayName: name ?? "Unknown user",
                                        email: email ?? "", requestedRole: role))
        }
        return requests.sorted { $0.displayName < $1.displayName }
    }

    func admins() async throws -> [AdminMember] {
        let snapshot = try await db.collection("users")
            .whereField("role", isEqualTo: UserRole.admin.rawValue)
            .getDocuments()
        return snapshot.documents.map {
            AdminMember(id: $0.documentID, displayName: $0.data()["displayName"] as? String ?? "Admin")
        }
    }

    func approve(_ request: RoleRequest, by admin: AppUser) async throws {
        try await review(request, approved: true, by: admin)
    }

    func decline(_ request: RoleRequest, by admin: AppUser) async throws {
        try await review(request, approved: false, by: admin)
    }

    private func review(_ request: RoleRequest, approved: Bool, by admin: AppUser) async throws {
        let userRef = db.collection("users").document(request.uid)
        // Someone can delete their account while the request is waiting. Then there's no
        // profile to change, and updating it would make the whole batch fail.
        let hasProfile = try await userRef.getDocument().exists
        if approved && !hasProfile { throw RoleRequestError.accountDeleted }
        let batch = db.batch()

        batch.updateData([
            "status": approved ? "approved" : "declined",
            "reviewedBy": admin.id,
            "reviewedAt": FieldValue.serverTimestamp()
        ], forDocument: db.collection("roleRequests").document(request.id))

        var userChanges: [String: Any] = ["pendingRoleRequest": FieldValue.delete()]
        if approved {
            userChanges["role"] = request.requestedRole.rawValue
        }
        if hasProfile { batch.updateData(userChanges, forDocument: userRef) }

        batch.setData([
            "actorId": admin.id,
            "actorName": admin.displayName,
            "action": approved ? "approveRole" : "declineRole",
            "targetRef": "users/\(request.uid)",
            "reason": "\(request.requestedRole.displayName) request from \(request.displayName)",
            "createdAt": FieldValue.serverTimestamp()
        ], forDocument: db.collection("auditLog").document())

        try await batch.commit()
        guard hasProfile else { return }
        await NotificationSender.send(to: request.uid, icon: approved ? "checkmark.seal" : "xmark.seal",
                                      title: approved ? "You're now a \(request.requestedRole.displayName)" : "Role request declined",
                                      body: approved ? "Go to your home screen to open your new dashboard."
                                                     : "You can keep playing and ask again later.")
    }
}
