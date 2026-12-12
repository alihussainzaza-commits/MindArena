//
//  GameStartNotifier.swift
//  MindArena
//
//  Created by Ali Hussain on 12/12/2026.
//

import UIKit
import UserNotifications

// Tells a ready player that their game started while they were in another app,
// so they can come back before missing questions.
final class GameStartNotifier {
    static let shared = GameStartNotifier()

    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    private init() {}

    // Asked once, the first time the player taps "I'm ready".
    func requestPermission() async {
        let center = UNUserNotificationCenter.current()
        guard await center.notificationSettings().authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.alert, .sound])
    }

    // iOS pauses apps soon after they leave the screen. This asks for extra
    // time so the lobby keeps listening for the host to start the game.
    func keepListening() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Room lobby") { [weak self] in
            self?.stopListening()
        }
    }

    func stopListening() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    // Only sent when the app isn't on screen. In the app they see the match open.
    func notifyGameStarted(in room: GameRoom) {
        defer { stopListening() }
        guard UIApplication.shared.applicationState != .active else { return }
        let content = UNMutableNotificationContent()
        content.title = "Your game has started!"
        content.body = "\(room.name) is live. Come back now so you don't miss a question."
        content.sound = .default
        let request = UNNotificationRequest(identifier: "room-started-\(room.id)",
                                            content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
