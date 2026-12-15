//
//  ServerClock.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 15/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseDatabase

// The server's time on this phone. Phone clocks can be a few seconds off,
// so the countdown uses this instead of Date.now and every player sees the same timer.
enum ServerClock {
    // Server time minus phone time, in seconds. Realtime Database keeps it up to date.
    private(set) static var offset: TimeInterval = 0
    private static var isWatching = false

    static var now: Date { Date.now.addingTimeInterval(offset) }

    // Starts listening to the offset once. Safe to call from every match screen.
    static func start() {
        guard !isWatching, FirebaseApp.app() != nil else { return }
        isWatching = true
        Database.database().reference(withPath: ".info/serverTimeOffset").observe(.value) { snapshot in
            let milliseconds = (snapshot.value as? NSNumber)?.doubleValue ?? 0
            Task { @MainActor in offset = milliseconds / 1000 }
        }
    }
}
