//
//  GuestRoomView.swift
//  MindArena
//
//  Created by Ali Hussain on 12/12/2026.
//

import SwiftUI

// Finds the room a guest joined with their code, then shows its lobby.
@MainActor
@Observable
final class GuestRoomViewModel {
    let code: String
    private(set) var room: GameRoom?
    private(set) var errorMessage: String?

    private let service: RoomServiceProtocol

    init(code: String, service: RoomServiceProtocol? = nil) {
        self.code = code
        self.service = service ?? FirestoreRoomService()
    }

    func load() async {
        guard room == nil else { return }
        errorMessage = nil
        do {
            room = try await service.room(withCode: code)
        } catch let error as RoomJoinError {
            errorMessage = "\(error.errorDescription ?? "") \(error.advice)"
        } catch {
            errorMessage = "We couldn't load the room. Check your connection and try again."
        }
    }
}

struct GuestRoomView: View {
    @State private var model: GuestRoomViewModel
    private let onLeave: () -> Void

    init(code: String, onLeave: @escaping () -> Void) {
        _model = State(initialValue: GuestRoomViewModel(code: code))
        self.onLeave = onLeave
    }

    var body: some View {
        Group {
            if let room = model.room {
                RoomLobbyView(room: room, onLeave: onLeave)
            } else if let error = model.errorMessage {
                RoomScreen(navigationTitle: "Room \(model.code)") {
                    EmptyStateView(icon: "exclamationmark.triangle", title: "Couldn't open the room",
                                   message: error)
                    PrimaryButton("Try again", icon: "arrow.clockwise") {
                        Task { await model.load() }
                    }
                    SecondaryButton("Leave", icon: "rectangle.portrait.and.arrow.forward", action: onLeave)
                }
            } else {
                ProgressView("Opening room \(model.code)…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .maScreenBackground()
            }
        }
        .task { await model.load() }
    }
}

#Preview("Guest room · dark") {
    NavigationStack {
        GuestRoomView(code: "MIND42") {}
    }
    .environment({
        let store = SessionStore()
        store.debugSignIn(as: SeedData.player)
        return store
    }())
    .preferredColorScheme(.dark)
}

#Preview("Guest room · light") {
    NavigationStack {
        GuestRoomView(code: "MIND42") {}
    }
    .environment({
        let store = SessionStore()
        store.debugSignIn(as: SeedData.player)
        return store
    }())
    .preferredColorScheme(.light)
}
