//
//  RoomRoute.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Screens in the multiplayer flow that get pushed onto a NavigationStack.
// The match itself (countdown → question → results) is shown full screen from the lobby.
enum RoomRoute: Hashable {
    case browser
    case joinCode
    case lobby(GameRoom)
}

extension View {
    // Lets any NavigationStack open the room screens. Add it once to the stack's root view.
    func roomDestinations() -> some View {
        navigationDestination(for: RoomRoute.self) { route in
            switch route {
            case .browser:
                RoomBrowserView()
            case .joinCode:
                JoinRoomCodeView()
            case .lobby(let room):
                RoomLobbyView(room: room)
            }
        }
    }
}
