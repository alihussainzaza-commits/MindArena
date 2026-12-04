//
//  NotificationService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

// Reads and updates a user's notifications.
protocol NotificationServiceProtocol: Sendable {
    func notifications(for role: UserRole) async -> [AppNotification]
    func markAllRead(for role: UserRole) async
    func markRead(_ id: String) async
}

// MARK: - Test version

// Keeps the read state in memory so it stays the same between screens.
@MainActor
final class MockNotificationService: NotificationServiceProtocol {
    static let shared = MockNotificationService()

    private var items = SeedData.notifications

    func notifications(for role: UserRole) async -> [AppNotification] {
        // Each role only sees its own updates.
        items.filter { $0.role == role }.sorted { $0.date > $1.date }
    }

    func markAllRead(for role: UserRole) async {
        for index in items.indices where items[index].role == role {
            items[index].isRead = true
        }
    }

    func markRead(_ id: String) async {
        if let index = items.firstIndex(where: { $0.id == id }) {
            items[index].isRead = true
        }
    }
}
