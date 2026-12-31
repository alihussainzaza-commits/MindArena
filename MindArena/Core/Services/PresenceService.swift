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

// One phone's side: tells the room we're here and notices when we drop.
// Players use it, and so does the host.
@MainActor
@Observable
final class PresenceService {
    // False while the phone has no network or can't reach Firebase.
    private(set) var isOnline = true
    // When the connection dropped, while it's still down.
    private(set) var lostAt: Date?
    // Runs before we say we're back, with the time we dropped (nil the first time).
    // The host uses it to move the timer on before the players carry on.
    var onReturn: ((Date?) async -> Void)?
    // True after the first connection is fully set up.
    private(set) var isReady = false
    // In the match, also write lastBeat every 5 s, so the others notice a sudden drop sooner.
    var sendsBeat = false
    private var beatTask: Task<Void, Never>?

    private let roomId: String
    private let uid: String
    private var hasNetwork = true
    private var isConnected = false
    // .info/connected starts as false, so it only counts as a drop after the first connect.
    private var hasConnectedOnce = false
    private var isStopped = false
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
        // Only counts as connected again once Firebase says so.
        isConnected = false
        Database.database().goOffline()
        Database.database().goOnline()
    }

    // The match ended or the player left on purpose, so nobody has to wait 45 s for them.
    func stop() {
        isStopped = true
        beatTask?.cancel()
        beatTask = nil
        monitor.cancel()
        guard let connectedHandle else { return }
        connectedRef.removeObserver(withHandle: connectedHandle)
        self.connectedHandle = nil
        ref.cancelDisconnectOperations()
        ref.removeValue()
    }

    private func connectionChanged(_ connected: Bool) {
        guard !isStopped else { return }
        guard connected, let onReturn else {
            isConnected = connected
            if connected { sayOnline() }
            update()
            return
        }
        Task {
            let droppedAt = await savedDrop() ?? lostAt
            await onReturn(droppedAt)
            guard !isStopped else { return }
            isConnected = true
            sayOnline()
            update()
        }
    }

    private func sayOnline() {
        hasConnectedOnce = true
        isReady = true
        // Set up the "I dropped" message first, then say we're here.
        ref.onDisconnectSetValue(["online": false, "disconnectedAt": ServerValue.timestamp()])
        ref.setValue(["online": true, "lastSeen": ServerValue.timestamp()])
        startBeat()
    }

    // Only for the "lost connection" banner, not for the 45 s seat.
    private func startBeat() {
        guard sendsBeat, beatTask == nil, !isStopped else { return }
        beatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard let self, !Task.isCancelled else { return }
                // Never after stop(), so a removed entry isn't written again.
                guard !isStopped else { return }
                if isConnected && hasNetwork { sendBeat() }
            }
        }
    }

    // Not awaited, so a slow write never holds up the next beat.
    private func sendBeat() {
        ref.updateChildValues(["lastBeat": ServerValue.timestamp()]) { _, _ in }
    }

    // The time the server saw us drop. This also works after the app was closed.
    private func savedDrop() async -> Date? {
        guard let data = try? await ref.getData().value as? [String: Any],
              data["online"] as? Bool == false,
              let milliseconds = (data["disconnectedAt"] as? NSNumber)?.doubleValue else { return nil }
        return Date(timeIntervalSince1970: milliseconds / 1000)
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
        if isOnline {
            lostAt = nil
        } else if lostAt == nil {
            lostAt = ServerClock.now
        }
    }
}

// Reads everyone's presence in the room. The host watches the players,
// and the players watch the host.
@MainActor
@Observable
final class RoomPresenceWatcher {
    nonisolated struct Entry: Sendable {
        var online: Bool
        var disconnectedAt: Date?
        // Written every 5 s by a phone in the match. Only used for the banner.
        var lastBeat: Date? = nil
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
                let beat = (data["lastBeat"] as? NSNumber)?.doubleValue
                found[child.key] = Entry(online: data["online"] as? Bool ?? false,
                                         disconnectedAt: milliseconds.map { Date(timeIntervalSince1970: $0 / 1000) },
                                         lastBeat: beat.map { Date(timeIntervalSince1970: $0 / 1000) })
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
