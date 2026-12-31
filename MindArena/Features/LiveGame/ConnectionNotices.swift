//
//  ConnectionNotices.swift
//  MindArena
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import Foundation

// Turns the room's presence into short messages like "Sara lost connection",
// so everyone still in the live room knows when another player drops.
// Only for the banner: the 45 s seat, the scores and the pause don't use it.
struct ConnectionNotices {
    struct Notice: Equatable {
        enum Kind { case lost, back, left }
        let kind: Kind
        let text: String
    }

    // reconnectNow() causes a very short drop, so wait before saying anything.
    static let lostDelay: TimeInterval = 2
    // How long "back online" and "left" stay on screen.
    static let showSeconds: TimeInterval = 3
    // No beat for this long counts as offline, even if Firebase hasn't noticed yet.
    static let beatTimeout: TimeInterval = 15

    private var offlineSince: [String: Date] = [:]
    // Players we said "lost connection" about.
    private var shownLost: Set<String> = []
    // Removed, left or already announced as left. Nothing more is said about them.
    private var done: Set<String> = []
    private var recent: [(kind: Notice.Kind, name: String, until: Date)] = []

    // The messages to show now, most recent first. The host's own drop is already
    // shown by the "Host offline" note, so for the host only "back online" is added.
    mutating func update(entries: [String: RoomPresenceWatcher.Entry], players: [RoomPlayer],
                         removedIDs: Set<String> = [], hostId: String, myId: String,
                         isEnded: Bool, now: Date) -> [Notice] {
        guard !isEnded else {
            self = ConnectionNotices()
            return []
        }
        var people = players.map { (id: $0.id, name: $0.nickname, connection: $0.connection) }
        if !hostId.isEmpty, !people.contains(where: { $0.id == hostId }) {
            people.append((id: hostId, name: "", connection: .connected))
        }
        var lostNames: [String] = []
        for person in people where person.id != myId && !done.contains(person.id) {
            let isHost = person.id == hostId
            let name = isHost ? "The host" : person.name
            let entry = entries[person.id]
            if removedIDs.contains(person.id) || person.connection == .removed {
                forget(person.id)
                continue
            }
            // The 45 s ran out (or the host gave the seat up) after we said they dropped.
            if shownLost.contains(person.id) && (person.connection == .left || seatExpired(entry, now: now)) {
                forget(person.id)
                if !isHost { recent.append((.left, name, now.addingTimeInterval(Self.showSeconds))) }
                continue
            }
            // Left on purpose, or finished: no message.
            if person.connection == .left {
                forget(person.id)
                continue
            }
            // No entry means they left on purpose or never had one (demo players): treat as online,
            // but never as "back online".
            guard let entry else {
                offlineSince[person.id] = nil
                shownLost.remove(person.id)
                continue
            }
            if isOffline(entry, isHost: isHost, now: now) {
                let since = offlineSince[person.id] ?? now
                offlineSince[person.id] = since
                if now.timeIntervalSince(since) >= Self.lostDelay { shownLost.insert(person.id) }
                if shownLost.contains(person.id) && !isHost { lostNames.append(name) }
            } else {
                offlineSince[person.id] = nil
                if shownLost.remove(person.id) != nil {
                    recent.append((.back, name, now.addingTimeInterval(Self.showSeconds)))
                }
            }
        }
        recent.removeAll { $0.until <= now }

        var notices: [Notice] = []
        let back = recent.filter { $0.kind == .back }.map(\.name)
        if let names = Self.join(back) {
            notices.append(Notice(kind: .back, text: "\(names) \(back.count == 1 ? "is" : "are") back online"))
        }
        if let names = Self.join(recent.filter { $0.kind == .left }.map(\.name)) {
            notices.append(Notice(kind: .left, text: "\(names) left the game"))
        }
        if let names = Self.join(lostNames) {
            notices.append(Notice(kind: .lost, text: "\(names) lost connection"))
        }
        return notices
    }

    private mutating func forget(_ id: String) {
        offlineSince[id] = nil
        shownLost.remove(id)
        done.insert(id)
    }

    // Same rule as RoomPresenceWatcher.connection(of:), but with the time passed in.
    private func seatExpired(_ entry: RoomPresenceWatcher.Entry?, now: Date) -> Bool {
        guard let entry, !entry.online, let droppedAt = entry.disconnectedAt else { return false }
        return now.timeIntervalSince(droppedAt) > Double(TimedQuestionViewModel.reserveSeconds)
    }

    // The host's beat isn't used, so "back online" always follows the "Host offline" note.
    private func isOffline(_ entry: RoomPresenceWatcher.Entry, isHost: Bool, now: Date) -> Bool {
        guard entry.online else { return true }
        guard !isHost, let beat = entry.lastBeat else { return false }
        return now.timeIntervalSince(beat) > Self.beatTimeout
    }

    // "Sara", "Sara and Omar" or "3 players".
    private static func join(_ names: [String]) -> String? {
        switch names.count {
        case 0: nil
        case 1: names[0]
        case 2: "\(names[0]) and \(names[1])"
        default: "\(names.count) players"
        }
    }
}
