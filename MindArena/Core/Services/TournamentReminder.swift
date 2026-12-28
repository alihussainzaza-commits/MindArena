//
//  TournamentReminder.swift
//  MindArena
//
//  Created by Ali Hussain on 28/12/2026.
//

import Foundation
import UserNotifications

// Reminds registered players 5 minutes before the start, because a player
// who isn't there when a round starts loses the match.
enum TournamentReminder {
    private static func id(_ tournament: Tournament) -> String { "tournament-start-\(tournament.id)" }

    static func schedule(for tournament: Tournament) async {
        let left = tournament.startAt.timeIntervalSince(ServerClock.now) - 300
        guard left > 1 else { return }
        let content = UNMutableNotificationContent()
        content.title = "\(tournament.name) starts in 5 minutes"
        content.body = "Open the tournament and stay there. Your first match starts by itself."
        content.sound = .default
        // The same id replaces the old reminder if the host changed the time.
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: left, repeats: false)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: id(tournament), content: content, trigger: trigger))
    }

    static func cancel(for tournament: Tournament) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id(tournament)])
    }
}
