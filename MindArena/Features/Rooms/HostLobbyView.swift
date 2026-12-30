//
//  HostLobbyView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI
import UIKit

// The host's view of the lobby: who has joined, who is ready, and when the game can start.
@MainActor
@Observable
final class HostLobbyViewModel {
    private(set) var room: GameRoom
    var playerToRemove: RoomPlayer?
    var errorMessage: String?

    private let service: RoomServiceProtocol
    private var listener: RoomListener?
    // Finds players who closed the app without leaving.
    private let presence: RoomPresenceWatcher
    private var goneSince: [String: Date] = [:]

    init(room: GameRoom, service: RoomServiceProtocol? = nil) {
        self.room = room
        self.service = service ?? FirestoreRoomService()
        self.presence = RoomPresenceWatcher(roomId: room.id)
    }

    isolated deinit {
        listener?.stop()
        presence.stop()
    }

    var everyoneReady: Bool {
        !room.players.isEmpty && room.players.allSatisfy(\.isReady)
    }

    // Needs at least 2 players and everyone ready.
    var canStart: Bool {
        room.players.count >= RoomLobbyViewModel.minimumPlayers && everyoneReady
    }

    // Real players come from Firestore. With sample data, players join and
    // get ready one by one, like they would in a real lobby.
    func watchPlayers(level: Int = 1) async {
        await takeSeat(level: level)
        guard service.syncsLive else {
            await simulateArrivals()
            return
        }
        if listener == nil {
            listener = service.listen(to: room) { [weak self] updated in
                self?.room = updated
            }
            presence.start()
        }
        while !Task.isCancelled && listener != nil {
            try? await Task.sleep(for: .seconds(2))
            await freeAbandonedSeats()
        }
    }

    // A host who plays is a player too, and always ready.
    private func takeSeat(level: Int) async {
        guard room.hostPlays, !room.players.contains(where: { $0.id == room.hostId }) else { return }
        let me = RoomPlayer(id: room.hostId, nickname: room.hostName, level: level, isReady: true)
        do {
            room = try await service.join(room, as: me)
        } catch {
            errorMessage = "You didn't get a seat. Open the lobby again."
        }
    }

    // Away for more than 45 s. It waits a little longer before freeing the seat, because
    // someone who just joined again can still show their old status for a moment.
    private func freeAbandonedSeats() async {
        for player in room.players where player.id != room.hostId {
            guard presence.connection(of: player.id) == .left else {
                goneSince[player.id] = nil
                continue
            }
            let since = goneSince[player.id] ?? .now
            goneSince[player.id] = since
            guard Date.now.timeIntervalSince(since) > 6 else { continue }
            goneSince[player.id] = nil
            await service.leave(room, playerID: player.id)
        }
    }

    private func simulateArrivals() async {
        let arrivals = SeedData.roomRegulars.prefix(min(3, room.maxPlayers))
        for var player in arrivals where !room.players.contains(where: { $0.id == player.id }) {
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            player.isReady = false
            room.players.append(player)
        }
        for index in room.players.indices {
            try? await Task.sleep(for: .seconds(0.8))
            guard !Task.isCancelled, room.players.indices.contains(index) else { return }
            room.players[index].isReady = true
        }
    }

    // Admin only, for the demo. They're ready straight away.
    func addDemoPlayer() async {
        guard !room.isFull, let player = DemoPlayers.nextPlayer(in: room),
              let firestore = service as? FirestoreRoomService, service.syncsLive else { return }
        do {
            try await firestore.addDemoPlayer(player, to: room)
        } catch {
            errorMessage = "The fake player couldn't be added."
        }
    }

    func remove(_ player: RoomPlayer) {
        room.players.removeAll { $0.id == player.id }
        Task { await service.remove(playerID: player.id, from: room) }
    }

    // Sets the room live so every player's lobby opens the match.
    func start() async -> GameRoom {
        stopListening()
        await service.start(room)
        var live = room
        live.status = .live
        return live
    }

    // Ends the lobby for everyone. Players are told the room was closed.
    func close() async {
        stopListening()
        await service.close(room)
    }

    func stopListening() {
        listener?.stop()
        listener = nil
        presence.stop()
    }
}

struct HostLobbyView: View {
    @Environment(HostRouter.self) private var router
    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var model: HostLobbyViewModel
    @State private var showShare = false

    init(room: GameRoom) {
        _model = State(initialValue: HostLobbyViewModel(room: room))
    }

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Host lobby", isWide: true) {
            ScreenHeader(title: "Your room is ready") { roomInfo }

            SideBySide {
                playerList
            } trailing: {
                InfoNote(text: model.room.hostPlays ? "You need 1 more player."
                              : "You need 2 players. If you leave for 45 seconds, the game ends.",
                         icon: "person.2")

                VStack(spacing: MASpacing.sm) {
                    if session?.role == .admin {
                        SecondaryButton("Add fake player", icon: "person.badge.plus") {
                            Task { await model.addDemoPlayer() }
                        }
                    }
                    PrimaryButton("Start", icon: "play.fill", isEnabled: model.canStart) {
                        startGame()
                    }
                    SecondaryButton(router.isFriendRoom ? "Leave open" : "Back", icon: "chevron.left") {
                        model.stopListening()
                        router.popToRoot()
                    }
                    TextLink("Close room") {
                        Task {
                            await model.close()
                            router.popToRoot()
                        }
                    }
                }
            }
        }
        .task { await model.watchPlayers(level: session?.currentUser?.level ?? 1) }
        .alert("Lobby", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
        // "Auto-start when all ready" rooms start as soon as they can.
        .onChange(of: model.canStart) { _, canStart in
            if canStart && model.room.startMode == .autoWhenReady { startGame() }
        }
        .sheet(isPresented: $showShare) {
            ShareRoomCodeView(room: model.room)
        }
        .sheet(item: $model.playerToRemove) { player in
            RemovePlayerSheet(player: player, isLive: false) { _ in
                model.remove(player)
            }
        }
    }

    private var roomInfo: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSummary(room: model.room)
            CodeTiles(code: model.room.code)
            Button("Invite", systemImage: "square.and.arrow.up") { showShare = true }
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textLink)
                .frame(maxWidth: 420, minHeight: MASize.hitTarget)
        }
    }

    private var playerList: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack {
                RoomSectionHeader(title: "Players \(model.room.players.count)/\(model.room.maxPlayers)")
                if model.everyoneReady {
                    Label("All ready", systemImage: "checkmark")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textCorrect)
                }
            }
            SeatGrid(players: model.room.players, seats: model.room.maxPlayers, myID: model.room.hostId,
                     myColor: session?.currentUser?.avatarTint ?? Color.ma.primary) { model.playerToRemove = $0 }
        }
    }

    private func startGame() {
        Task {
            let live = await model.start()
            router.replaceTop(with: .live(live))
        }
    }
}

// MARK: - Share code

// Big room code the host can copy or share.
struct ShareRoomCodeView: View {
    let room: GameRoom
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    private var inviteText: String {
        "Join my MindArena room \"\(room.name)\". Open the app, tap \"Join with a game code\" and enter \(room.code)."
    }

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Share code") {
                ScreenHeader(title: "Invite friends", subtitle: "Friends can join without an account.")

                Button {
                    UIPasteboard.general.string = room.code
                    copied = true
                } label: {
                    VStack(spacing: MASpacing.sm) {
                        Text(room.code)
                            .font(.system(size: 44, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color.ma.textPrimary)
                        Label(copied ? "Code copied" : "Tap to copy",
                              systemImage: copied ? "checkmark.circle.fill" : "doc.on.doc")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(copied ? Color.ma.textCorrect : Color.ma.textLink)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(MASpacing.xl)
                    .background(Color.ma.bgHighlight)
                    .clipShape(RoundedRectangle(cornerRadius: MARadius.hero, style: .continuous))
                }
                .buttonStyle(.pressable)
                .accessibilityLabel(copied ? "Room code \(room.code), copied" : "Room code \(room.code). Double tap to copy")

                ShareLink(item: inviteText) {
                    ButtonLabel(title: "Share", icon: "square.and.arrow.up")
                }
                .buttonStyle(.pressable)

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "What players see")
                    InfoNote(text: inviteText, icon: "envelope")
                }

                SecondaryButton("Back", icon: "chevron.left") { dismiss() }
            }
        }
        .presentationDetents([.large])
    }
}

// MARK: - Remove player

// Confirmation before removing a player, with a reason the player is told about.
struct RemovePlayerSheet: View {
    let player: RoomPlayer
    let isLive: Bool
    let onConfirm: (RemovalReason) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reason: RemovalReason = .disruptive

    private var firstName: String {
        player.nickname.split(separator: " ").first.map(String.init) ?? player.nickname
    }

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Remove player") {
                ScreenHeader(title: "Remove \(firstName)?",
                             subtitle: isLive
                                ? "Their points stay."
                                : nil)

                LobbyPlayerRow(player: player)

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "Reason")
                    Picker("Reason", selection: $reason) {
                        ForEach(RemovalReason.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.ma.textLink)
                }

                InfoNote(text: "They can't come back.",
                         icon: "bell")

                VStack(spacing: MASpacing.sm) {
                    Button(role: .destructive) {
                        onConfirm(reason)
                        dismiss()
                    } label: {
                        ButtonLabel(title: "Remove", icon: "person.badge.minus", style: .destructive)
                    }
                    .buttonStyle(.pressable)
                    SecondaryButton("Cancel") { dismiss() }
                }
            }
        }
    }
}

#Preview("Host lobby · dark") {
    NavigationStack {
        HostLobbyView(room: SeedData.rooms[0])
    }
    .environment(HostRouter())
    .preferredColorScheme(.dark)
}

#Preview("Share code · light") {
    ShareRoomCodeView(room: SeedData.rooms[0])
        .preferredColorScheme(.light)
}

#Preview("Remove player · dark") {
    RemovePlayerSheet(player: SeedData.roomRegulars[2], isLive: true) { _ in }
        .preferredColorScheme(.dark)
}
