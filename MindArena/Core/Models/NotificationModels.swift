//
//  NotificationModels.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

// A single update in the notification centre.
struct AppNotification: Identifiable, Hashable {
    let id: String
    var role: UserRole
    var icon: String
    var title: String
    var body: String
    var date: Date
    var isRead: Bool = false
}
