//
//  RoomLobbyView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI
import UIKit

// Keeps track of the players in the lobby and who is ready.
@MainActor
@Observable
final class RoomLobbyViewModel {
    private(set) var room: GameRoom
    private(set) var currentUserID = ""
    // Seconds left before the match starts once everyone is ready.
    private(set) var countdown = 3
    var isMatchPresented = false

    // A room needs at least 2 players before the host can start.
    static let minimumPlayers = 2
    static let countdownSeconds = 3

    init(room: GameRoom) {
        self.room = room
    }

    var players: [RoomPlayer] { room.players }

    var me: RoomPlayer? { room.players.first { $0.id == currentUserID } }

    var readyCount: Int { room.players.filter(\.isReady).count }

    var everyoneReady: Bool {
        room.players.count >= Self.minimumPlayers && readyCount == room.players.count
    }

    // Adds the signed-in user to the roster (they start as not ready).
    func enter(as user: AppUser?) {
        let id = user?.id ?? "you"
        currentUserID = id
        guard !room.players.contains(where: { $0.id == id }) else { return }
        let me = RoomPlayer(id: id, nickname: user?.displayName ?? "You", level: user?.level ?? 1)
        room.players.insert(me, at: 0)
    }

    func toggleReady() {
        guard let index = room.players.firstIndex(where: { $0.id == currentUserID }) else { return }
        room.players[index].isReady.toggle()
    }

    // Counts down, then opens the match. Cancelled automatically if someone un-readies.
    func runCountdown() async {
        guard everyoneReady else { return }
        countdown = Self.countdownSeconds
        while countdown > 0 {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, everyoneReady else { return }
            countdown -= 1
        }
        isMatchPresented = true
    }

    // After a match, everyone goes back to "not ready" for the next round.
    func resetAfterMatch() {
        if let index = room.players.firstIndex(where: { $0.id == currentUserID }) {
            room.players[index].isReady = false
        }
    }
}

struct RoomLobbyView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var model: RoomLobbyViewModel
    @State private var copied = false

    init(room: GameRoom) {
        _model = State(initialValue: RoomLobbyViewModel(room: room))
    }

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Room lobby") {
            ScreenHeader(contextLabel: "Player · Room lobby", title: model.room.name)

            roomInfoCard

            if model.everyoneReady {
                readyCard
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Players \(model.players.count)/\(model.room.maxPlayers)")
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.players) { player in
                        LobbyPlayerRow(player: player, isCurrentUser: player.id == model.currentUserID)
                    }
                }
            }

            InfoNote(text: "Ready? \(model.room.hostName) starts when everyone is set. If disconnected, your spot is held for 45 seconds.",
                     icon: "wifi")

            VStack(spacing: MASpacing.sm) {
                let isReady = model.me?.isReady ?? false
                PrimaryButton(isReady ? "Not ready" : "I'm ready",
                              icon: isReady ? "xmark.circle" : "checkmark.circle") {
                    model.toggleReady()
                }
                SecondaryButton("Leave room", icon: "rectangle.portrait.and.arrow.forward") {
                    dismiss()
                }
            }
        }
        .onAppear { model.enter(as: session.currentUser) }
        // Restarts whenever the ready state changes, so un-readying cancels the countdown.
        .task(id: model.everyoneReady) { await model.runCountdown() }
        .fullScreenCover(isPresented: $model.isMatchPresented, onDismiss: model.resetAfterMatch) {
            MatchFlowView(room: model.room)
        }
    }

    private var roomInfoCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Room code")
                            .font(MAFont.contextLabel)
                            .textCase(.uppercase)
                            .foregroundStyle(Color.ma.textMuted)
                        Text(model.room.code)
                            .font(.title2.weight(.bold).monospaced())
                            .foregroundStyle(Color.ma.textPrimary)
                    }
                    .accessibilityElement(children: .combine)
                    Spacer()
                    Button {
                        UIPasteboard.general.string = model.room.code
                        copied = true
                    } label: {
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(Color.ma.textLink)
                            .frame(minHeight: MASize.hitTarget)
                    }
                    .accessibilityLabel(copied ? "Room code copied" : "Copy room code")
                    ShareLink(item: "Join my MindArena room \"\(model.room.name)\" with code \(model.room.code)") {
                        Label("Invite", systemImage: "square.and.arrow.up")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(Color.ma.textLink)
                            .frame(minHeight: MASize.hitTarget)
                    }
                }
                HStack(spacing: MASpacing.sm) {
                    CategoryIconTile(category: model.room.category, size: 28)
                    Text("Hosted by \(model.room.hostName) · \(model.room.categoryName)")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                }
                Text("\(model.room.questionCount) questions · \(model.room.timerText) · Up to \(model.room.maxPlayers) players")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
    }

    // Shown once every player is ready.
    private var readyCard: some View {
        CardView(fill: Color.ma.bgSelected) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Label("You're ready!", systemImage: "checkmark.seal.fill")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.correct)
                Text("\(model.readyCount) of \(model.players.count) players ready. All set. Let's play.")
                    .font(MAFont.body)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(model.room.hostName) is starting the match. It starts automatically in \(model.countdown) seconds.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                    .contentTransition(.numericText())
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Lobby · dark") {
    NavigationStack {
        RoomLobbyView(room: SeedData.rooms[0])
    }
    .environment({
        let store = SessionStore()
        store.debugSignIn(as: SeedData.player)
        return store
    }())
    .preferredColorScheme(.dark)
}

#Preview("Lobby · light") {
    NavigationStack {
        RoomLobbyView(room: SeedData.rooms[0])
    }
    .environment({
        let store = SessionStore()
        store.debugSignIn(as: SeedData.player)
        return store
    }())
    .preferredColorScheme(.light)
}
