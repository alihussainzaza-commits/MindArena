//
//  SeedData+Notifications.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

extension SeedData {
    private static func ago(hours: Double) -> Date {
        Date.now.addingTimeInterval(-hours * 3600)
    }

    static let notifications: [AppNotification] = [
        // Player
        AppNotification(id: "p1", role: .player, icon: "medal", title: "Quick Thinker unlocked",
                        body: "5 correct answers in under 10 seconds.", date: ago(hours: 1)),
        AppNotification(id: "p2", role: .player, icon: "person.2", title: "Room invitation",
                        body: "Maya invited you to Mind Sprint (MIND42).", date: ago(hours: 3)),
        AppNotification(id: "p3", role: .player, icon: "trophy", title: "Campus Cup starts soon",
                        body: "Be on the tournament page on Jan 2. It starts by itself.", date: ago(hours: 20), isRead: true),

        // Quiz creator
        AppNotification(id: "c1", role: .quizCreator, icon: "arrow.uturn.backward", title: "Memory Match needs edits",
                        body: "Add an explanation to question 6.", date: ago(hours: 2)),
        AppNotification(id: "c2", role: .quizCreator, icon: "checkmark.seal", title: "Question approved",
                        body: "A Mind Sprint question was approved.", date: ago(hours: 6), isRead: true),

        // Challenge host
        AppNotification(id: "h1", role: .challengeHost, icon: "tray.full", title: "New quiz submitted for Campus Cup",
                        body: "Nina Park offered Mind Sprint to your event.", date: ago(hours: 1)),
        AppNotification(id: "h2", role: .challengeHost, icon: "person.badge.plus", title: "New registration",
                        body: "Mia Torres registered for Campus Cup.", date: ago(hours: 5), isRead: true),

        // Admin
        AppNotification(id: "a1", role: .admin, icon: "checklist", title: "Review queue updated",
                        body: "5 questions are waiting for review.", date: ago(hours: 1)),
        AppNotification(id: "a2", role: .admin, icon: "flag", title: "New report",
                        body: "A player reported a published question.", date: ago(hours: 4))
    ]
}
