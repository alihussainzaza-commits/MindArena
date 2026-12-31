//
//  FirestoreNotificationService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 12/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore

// The signed-in user's notifications from users/{uid}/notifications.
// Each user only has their own, so the role isn't needed to filter them.
struct FirestoreNotificationService: NotificationServiceProtocol {
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil && Auth.auth().currentUser != nil }
    private var db: Firestore { Firestore.firestore() }

    private var mine: CollectionReference? {
        guard let uid = Auth.auth().currentUser?.uid else { return nil }
        return db.collection("users").document(uid).collection("notifications")
    }

    func notifications(for role: UserRole) async -> [AppNotification] {
        guard isFirebaseReady, let mine else { return await MockNotificationService.shared.notifications(for: role) }
        let snapshot = try? await mine.order(by: "createdAt", descending: true).limit(to: 50).getDocuments()
        return (snapshot?.documents ?? []).map { document in
            let data = document.data()
            return AppNotification(id: document.documentID, role: role,
                                   icon: data["icon"] as? String ?? "bell",
                                   title: data["title"] as? String ?? "Update",
                                   body: data["body"] as? String ?? "",
                                   date: (data["createdAt"] as? Timestamp)?.dateValue() ?? .now,
                                   isRead: data["read"] as? Bool ?? false)
        }
    }

    func markAllRead(for role: UserRole) async {
        guard isFirebaseReady, let mine else { return await MockNotificationService.shared.markAllRead(for: role) }
        guard let unread = try? await mine.whereField("read", isEqualTo: false).getDocuments() else { return }
        let batch = db.batch()
        for document in unread.documents {
            batch.updateData(["read": true], forDocument: document.reference)
        }
        try? await batch.commit()
    }

    func markRead(_ id: String) async {
        guard isFirebaseReady, let mine else { return await MockNotificationService.shared.markRead(id) }
        try? await mine.document(id).updateData(["read": true])
    }
}

// Sends a notification to another user. Other features (badges, tournaments,
// role requests) can call this too.
enum NotificationSender {
    // The same message for a group, e.g. everyone registered for a tournament.
    static func send(toAll uids: [String], icon: String, title: String, body: String) async {
        for uid in uids { await send(to: uid, icon: icon, title: title, body: body) }
    }

    static func send(to uid: String, icon: String, title: String, body: String) async {
        guard FirebaseApp.app() != nil, !uid.isEmpty, !DemoPlayers.isDemo(uid) else { return }
        _ = try? await Firestore.firestore().collection("users").document(uid).collection("notifications")
            .addDocument(data: [
                "icon": icon,
                "title": title,
                "body": body,
                "read": false,
                "createdAt": FieldValue.serverTimestamp()
            ])
    }
}
