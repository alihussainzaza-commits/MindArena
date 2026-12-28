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
            errorMessage = "You couldn't get a seat in your own game. Go back and open the lobby again."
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
            ScreenHeader(contextLabel: router.isFriendRoom ? "Friend room · Lobby" : "Challenge Host · Lobby", title: "Your room is ready")

            SideBySide {
                roomCard
                playerList
            } trailing: {
                InfoNote(text: model.room.hostPlays ? "You play too, so you need at least 1 more player. If you disconnect, the game pauses for 45 seconds."
                              : "Minimum 2 players. If the host disconnects, the game pauses for 45 seconds; if they do not return, it ends with earned scores saved.",
                         icon: "exclamationmark.shield")

                VStack(spacing: MASpacing.sm) {
                    PrimaryButton("Start game", icon: "play.fill", isEnabled: model.canStart) {
                        startGame()
                    }
                    SecondaryButton(router.isFriendRoom ? "Leave the lobby open" : "Back to hosting hub", icon: "chevron.left") {
                        model.stopListening()
                        router.popToRoot()
                    }
                    TextLink("Close room for everyone") {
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

    private var roomCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(spacing: MASpacing.md) {
                    CategoryIconTile(category: model.room.category)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.room.name)
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text("\(model.room.categoryName) · \(model.room.questionCount) questions · \(model.room.timerText)")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                }
                HStack {
                    Text(model.room.code)
                        .font(.title.weight(.bold).monospaced())
                        .foregroundStyle(Color.ma.textPrimary)
                        .accessibilityLabel("Room code \(model.room.code)")
                    Spacer()
                    TextLink("Copy code / invite") { showShare = true }
                }
            }
        }
    }

    private var playerList: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack {
                RoomSectionHeader(title: "Players \(model.room.players.count)/\(model.room.maxPlayers)")
                if model.everyoneReady {
                    Label("All ready", systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textCorrect)
                }
            }
            if model.room.players.isEmpty {
                EmptyStateView(icon: "person.2", title: "Waiting for players",
                               message: "Share the room code so players can join.")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.room.players) { player in
                        HStack(spacing: MASpacing.sm) {
                            LobbyPlayerRow(player: player, isCurrentUser: player.id == model.room.hostId)
                            if player.id != model.room.hostId {
                                Button {
                                    model.playerToRemove = player
                                } label: {
                                    Image(systemName: "person.badge.minus")
                                        .foregroundStyle(Color.ma.textError)
                                        .frame(width: MASize.hitTarget, height: MASize.hitTarget)
                                }
                                .accessibilityLabel("Remove \(player.nickname)")
                            }
                        }
                    }
                }
            }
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
                ScreenHeader(contextLabel: "\(room.name) · Invite", title: "Bring your people",
                             subtitle: "Share this code with your friends. They can enter it on the welcome screen and join as guests.")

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
                .buttonStyle(.plain)
                .accessibilityLabel(copied ? "Room code \(room.code), copied" : "Room code \(room.code). Double tap to copy")

                ShareLink(item: inviteText) {
                    ButtonLabel(title: "Share invite", icon: "square.and.arrow.up")
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "What players see")
                    InfoNote(text: inviteText, icon: "envelope")
                }

                SecondaryButton("Return to lobby", icon: "chevron.left") { dismiss() }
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
                ScreenHeader(contextLabel: "Challenge Host · Manage players",
                             title: "Remove this player?",
                             subtitle: isLive
                                ? "Removing \(firstName) takes them out of the match. Their earned points stay in the standings."
                                : "Removing \(firstName) frees a seat before play.")

                LobbyPlayerRow(player: player)

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "Reason")
                    Picker("Reason", selection: $reason) {
                        ForEach(RemovalReason.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.ma.textLink)
                }

                InfoNote(text: "The player is notified and cannot rejoin this room. Other players keep playing.",
                         icon: "bell")

                VStack(spacing: MASpacing.sm) {
                    Button(role: .destructive) {
                        onConfirm(reason)
                        dismiss()
                    } label: {
                        Label("Confirm removal", systemImage: "person.badge.minus")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: MASize.buttonLarge)
                            .foregroundStyle(Color.ma.textOnPrimary)
                            .background(Color.ma.wrong)
                            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    SecondaryButton("Keep player") { dismiss() }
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
