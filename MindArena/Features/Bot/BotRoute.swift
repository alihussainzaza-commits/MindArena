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
}

extension View {
    // Lets any NavigationStack open the bot screens.
    func botDestinations() -> some View {
        navigationDestination(for: BotRoute.self) { route in
            switch route {
            case .setup: BotSetupView()
            case .history: BotHistoryView()
            }
        }
    }
}

// Atlas the bot, drawn with a symbol that changes with its mood.
struct AtlasView: View {
    var mood: BotMood = .neutral
    var size: CGFloat = 64

    var body: some View {
        Image(systemName: mood.icon)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(Color.ma.textOnPrimary)
            .frame(width: size, height: size)
            .background(Color.ma.creativity)
            .clipShape(Circle())
            .accessibilityLabel(mood.label)
    }
}
