//
//  RoomLobbyView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI
import UIKit

// Keeps track of the players in the lobby and who is ready. With Firestore the
// players and the start of the game come from the listener; with sample data
// the lobby counts down by itself once everyone is ready.
@MainActor
@Observable
final class RoomLobbyViewModel {
    private(set) var room: GameRoom
    private(set) var currentUserID = ""
    // Seconds left before the match starts once everyone is ready.
    private(set) var countdown = 3
    var isMatchPresented = false
    // Set when the player can't stay in the room (removed, closed, couldn't join).
    var exitMessage: String?

    // A room needs at least 2 players before the host can start.
    static let minimumPlayers = 2
    static let countdownSeconds = 3

    private let service: RoomServiceProtocol
    private var listener: RoomListener?
    // Stops the same match opening again after the player closes it.
    private var hasPlayedThisMatch = false

    init(room: GameRoom, service: RoomServiceProtocol? = nil) {
        self.room = room
        self.service = service ?? FirestoreRoomService()
    }

    isolated deinit {
        listener?.stop()
    }

    var syncsLive: Bool { service.syncsLive }

    var players: [RoomPlayer] { room.players }

    var me: RoomPlayer? { room.players.first { $0.id == currentUserID } }

    var readyCount: Int { room.players.filter(\.isReady).count }

    var everyoneReady: Bool {
        room.players.count >= Self.minimumPlayers && readyCount == room.players.count
    }

    // Takes a seat in the room (as not ready) and starts listening for changes.
    func enter(as user: AppUser?) async {
        guard currentUserID.isEmpty else { return }
        let id = user?.id ?? "you"
        currentUserID = id
        let me = RoomPlayer(id: id, nickname: user?.displayName ?? "You", level: user?.level ?? 1)
        do {
            room = try await service.join(room, as: me)
        } catch let error as RoomJoinError {
            exitMessage = "\(error.errorDescription ?? "") \(error.advice)"
            return
        } catch {
            exitMessage = "We couldn't join this room. Check your connection and try again."
            return
        }
        listener = service.listen(to: room) { [weak self] updated in
            self?.apply(updated)
        }
        apply(room)
    }

    func toggleReady() {
        guard let index = room.players.firstIndex(where: { $0.id == currentUserID }) else { return }
        room.players[index].isReady.toggle()
        let isReady = room.players[index].isReady
        Task {
            await service.setReady(isReady, playerID: currentUserID, in: room)
            if isReady { await GameStartNotifier.shared.requestPermission() }
        }
    }

    func leave() async {
        listener?.stop()
        listener = nil
        GameStartNotifier.shared.stopListening()
        await service.leave(room, playerID: currentUserID)
    }

    // Keeps listening for a little while when a ready player switches apps.
    func appMoved(to phase: ScenePhase) {
        if phase == .background, me?.isReady == true, room.status == .lobby {
            GameStartNotifier.shared.keepListening()
        } else if phase == .active {
            GameStartNotifier.shared.stopListening()
        }
    }

    // Sample data only: counts down, then opens the match. Cancelled if someone un-readies.
    func runCountdown() async {
        guard !syncsLive, everyoneReady else { return }
        countdown = Self.countdownSeconds
        while countdown > 0 {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, everyoneReady else { return }
            countdown -= 1
        }
        openMatch()
    }

    // After a match, the player goes back to "not ready" for the next round.
    func resetAfterMatch() {
        if let index = room.players.firstIndex(where: { $0.id == currentUserID }) {
            room.players[index].isReady = false
        }
        Task { await service.setReady(false, playerID: currentUserID, in: room) }
    }

    // MARK: Updates from Firestore

    private func apply(_ updated: GameRoom) {
        let wasReady = me?.isReady ?? false
        room = updated
        if updated.removedIDs.contains(currentUserID) {
            stopWithMessage("The host removed you from this room.")
            return
        }
        switch updated.status {
        case .ended:
            if !isMatchPresented { stopWithMessage("The host closed this room.") }
        case .live, .paused:
            if !hasPlayedThisMatch && !isMatchPresented && (wasReady || me?.isReady == true) {
                openMatch()
            }
        case .lobby:
            hasPlayedThisMatch = false
        }
    }

    private func openMatch() {
        hasPlayedThisMatch = true
        isMatchPresented = true
        // Lets the player know if they switched to another app.
        GameStartNotifier.shared.notifyGameStarted(in: room)
    }

    private func stopWithMessage(_ message: String) {
        listener?.stop()
        listener = nil
        GameStartNotifier.shared.stopListening()
        exitMessage = message
    }
}

struct RoomLobbyView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: RoomLobbyViewModel
    @State private var copied = false
    // Guests sign out when they leave, everyone else goes back a screen.
    private let onLeave: (() -> Void)?

    init(room: GameRoom, onLeave: (() -> Void)? = nil) {
        _model = State(initialValue: RoomLobbyViewModel(room: room))
        self.onLeave = onLeave
    }

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Room lobby", isWide: true) {
            ScreenHeader(contextLabel: "Player · Room lobby", title: model.room.name)

            SideBySide {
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
            } trailing: {
                InfoNote(text: "Ready? \(model.room.hostName) starts when everyone is set. If you switch apps we'll send you a notification when the game starts. If disconnected, your spot is held for 45 seconds.",
                         icon: "wifi")

                VStack(spacing: MASpacing.sm) {
                    let isReady = model.me?.isReady ?? false
                    PrimaryButton(isReady ? "Not ready" : "I'm ready",
                                  icon: isReady ? "xmark.circle" : "checkmark.circle") {
                        model.toggleReady()
                    }
                    SecondaryButton("Leave room", icon: "rectangle.portrait.and.arrow.forward") {
                        Task {
                            await model.leave()
                            exit()
                        }
                    }
                }
            }
        }
        // Leaving has to go through "Leave room" so the seat is freed.
        .navigationBarBackButtonHidden(true)
        .task { await model.enter(as: session.currentUser) }
        // Restarts whenever the ready state changes, so un-readying cancels the countdown.
        .task(id: model.everyoneReady) { await model.runCountdown() }
        .onChange(of: scenePhase) { _, phase in model.appMoved(to: phase) }
        .fullScreenCover(isPresented: $model.isMatchPresented, onDismiss: model.resetAfterMatch) {
            MatchFlowView(room: model.room, playerID: model.currentUserID)
        }
        .alert("Room update", isPresented: Binding(
            get: { model.exitMessage != nil },
            set: { if !$0 { model.exitMessage = nil } }
        )) {
            Button("OK") { exit() }
        } message: {
            Text(model.exitMessage ?? "")
        }
    }

    private func exit() {
        if let onLeave {
            onLeave()
        } else {
            dismiss()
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
                Text(model.syncsLive
                     ? "Waiting for \(model.room.hostName) to start the match."
                     : "\(model.room.hostName) is starting the match. It starts automatically in \(model.countdown) seconds.")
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
