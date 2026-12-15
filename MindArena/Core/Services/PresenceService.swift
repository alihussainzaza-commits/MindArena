//
//  PresenceService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 15/12/2026.
//

import Foundation
import Network
import FirebaseCore
import FirebaseDatabase

// Who is still connected during a live match, kept in Realtime Database at
// presence/{roomId}/{uid} = { online, lastSeen } or { online: false, disconnectedAt }.
// If a phone drops off, the server writes the "offline" part by itself (onDisconnect),
// so the host finds out even when the app can't say goodbye.

// The player's side: tells the room we're here and notices when we drop.
@MainActor
@Observable
final class PresenceService {
    // False while the phone has no network or can't reach Firebase.
    private(set) var isOnline = true

    private let roomId: String
    private let uid: String
    private var hasNetwork = true
    private var isConnected = false
    // .info/connected starts as false, so it only counts as a drop after the first connect.
    private var hasConnectedOnce = false
    private var connectedHandle: DatabaseHandle?
    private let monitor = NWPathMonitor()

    init(roomId: String, uid: String) {
        self.roomId = roomId
        self.uid = uid
    }

    private var ref: DatabaseReference {
        Database.database().reference(withPath: "presence/\(roomId)/\(uid)")
    }

    private var connectedRef: DatabaseReference {
        Database.database().reference(withPath: ".info/connected")
    }

    // Watches both Firebase's own connection and the phone's network.
    func start() {
        guard FirebaseApp.app() != nil, connectedHandle == nil else { return }
        ServerClock.start()
        connectedHandle = connectedRef.observe(.value) { [weak self] snapshot in
            let connected = snapshot.value as? Bool ?? false
            Task { @MainActor in self?.connectionChanged(connected) }
        }
        // The network monitor notices Wi-Fi going off straight away,
        // Firebase can take a few seconds to notice by itself.
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let hasNetwork = path.status == .satisfied
            Task { @MainActor in self.networkChanged(hasNetwork) }
        }
        monitor.start(queue: DispatchQueue(label: "mindarena.presence"))
    }

    // Forces Firebase to try again now instead of waiting for its own retry.
    func reconnectNow() {
        guard FirebaseApp.app() != nil else { return }
        Database.database().goOffline()
        Database.database().goOnline()
    }

    // The match ended or the player left on purpose, so nobody has to wait 45 s for them.
    func stop() {
        monitor.cancel()
        guard let connectedHandle else { return }
        connectedRef.removeObserver(withHandle: connectedHandle)
        self.connectedHandle = nil
        ref.cancelDisconnectOperations()
        ref.removeValue()
    }

    private func connectionChanged(_ connected: Bool) {
        isConnected = connected
        if connected {
            hasConnectedOnce = true
            // Set up the "I dropped" message first, then say we're here.
            ref.onDisconnectSetValue(["online": false, "disconnectedAt": ServerValue.timestamp()])
            ref.setValue(["online": true, "lastSeen": ServerValue.timestamp()])
        }
        update()
    }

    private func networkChanged(_ available: Bool) {
        let cameBack = available && !hasNetwork
        hasNetwork = available
        // Network is back, so don't wait for Firebase's slow retry.
        if cameBack { reconnectNow() }
        update()
    }

    private func update() {
        isOnline = hasNetwork && (isConnected || !hasConnectedOnce)
    }
}

// The host's side: reads everyone's presence in the room.
@MainActor
@Observable
final class RoomPresenceWatcher {
    nonisolated struct Entry: Sendable {
        var online: Bool
        var disconnectedAt: Date?
    }

    private(set) var entries: [String: Entry] = [:]
    private let roomId: String
    private var handle: DatabaseHandle?

    init(roomId: String) {
        self.roomId = roomId
    }

    private var ref: DatabaseReference {
        Database.database().reference(withPath: "presence/\(roomId)")
    }

    func start() {
        guard FirebaseApp.app() != nil, handle == nil else { return }
        ServerClock.start()
        handle = ref.observe(.value) { [weak self] snapshot in
            var found: [String: Entry] = [:]
            for case let child as DataSnapshot in snapshot.children {
                let data = child.value as? [String: Any] ?? [:]
                let milliseconds = (data["disconnectedAt"] as? NSNumber)?.doubleValue
                found[child.key] = Entry(online: data["online"] as? Bool ?? false,
                                         disconnectedAt: milliseconds.map { Date(timeIntervalSince1970: $0 / 1000) })
            }
            Task { @MainActor in self?.entries = found }
        }
    }

    func stop() {
        guard let handle else { return }
        ref.removeObserver(withHandle: handle)
        self.handle = nil
    }

    // nil means online (or not seen yet). Disconnected = still inside the 45 s,
    // left = the seat ran out (their points stay in the standings).
    func connection(of uid: String) -> PlayerConnection? {
        guard let entry = entries[uid], !entry.online else { return nil }
        guard let droppedAt = entry.disconnectedAt else { return .disconnected }
        let away = ServerClock.now.timeIntervalSince(droppedAt)
        return away > Double(TimedQuestionViewModel.reserveSeconds) ? .left : .disconnected
    }
}
