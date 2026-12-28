//
//  BotRoute.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// Screens the player can push from the Play tab.
enum BotRoute: Hashable {
    case setup
    case history
    // The same list, opened from the Progress tab.
    case progressHistory
}

extension View {
    // Lets any NavigationStack open the bot screens.
    func botDestinations() -> some View {
        navigationDestination(for: BotRoute.self) { route in
            switch route {
            case .setup: BotSetupView()
            case .history: BotHistoryView()
            case .progressHistory: BotHistoryView(showsPlay: true)
            }
        }
    }
}
