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
            ProgressView("Loading results…").frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top) {
            if model.isOffline {
                InfoNote(text: "You're offline. The game is paused for everyone. Reconnect in \(model.offlineSecondsLeft) seconds or it ends.",
                         icon: "wifi.slash", tint: Color.ma.textWarning)
                    .padding(.horizontal, MASpacing.page)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button(model.isPaused ? "Resume" : "Pause", systemImage: model.isPaused ? "play.fill" : "pause.fill") {
                        model.togglePause()
                    }
                    Button("End game for everyone", systemImage: "stop.fill", role: .destructive) { isEnding = true }
                } label: {
                    Label("Host controls", systemImage: "slider.horizontal.3")
                }
            }
        }
        .sheet(isPresented: $isEnding) {
            EndGameSheet(playerCount: model.activePlayers.count) { model.endGame() }
        }
    }
}
