//
//  HostPlayView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import SwiftUI

// The live game for a host who plays. They answer like the others, while
// their phone still moves everyone to the next question.
struct HostPlayView: View {
    let model: LiveHostViewModel
    @State private var link: RoomMatchLink
    @State private var isEnding = false

    init(model: LiveHostViewModel) {
        self.model = model
        _link = State(initialValue: RoomMatchLink(room: model.room, playerID: model.room.hostId))
    }

    var body: some View {
        TimedQuestionView(room: model.room, link: link, onLeave: {}) {
            LoadingView().frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top) {
            if model.isOffline {
                InfoNote(text: "You're offline. Come back in \(model.offlineSecondsLeft) seconds or the game ends.",
                         icon: "wifi.slash", tint: Color.ma.textWarning)
                    .padding(.horizontal, MASpacing.page)
            }
        }
        // Both are visible, so the host always sees how to get out.
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("End game") { isEnding = true }
            }
            ToolbarItem(placement: .primaryAction) {
                Button(model.isPaused ? "Resume" : "Pause", systemImage: model.isPaused ? "play.fill" : "pause.fill") {
                    model.togglePause()
                }
            }
        }
        .sheet(isPresented: $isEnding) {
            EndGameSheet(playerCount: model.activePlayers.count) { model.endGame() }
        }
    }
}
