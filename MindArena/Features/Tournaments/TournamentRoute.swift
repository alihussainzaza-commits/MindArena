//
//  TournamentRoute.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Player screens in the tournament flow.
enum TournamentRoute: Hashable {
    case listing
    case registration(Tournament)
    case details(Tournament)
    case bracket(Tournament)
    case matchLobby(Tournament)
}

extension View {
    // Lets any NavigationStack open the tournament screens.
    func tournamentDestinations() -> some View {
        navigationDestination(for: TournamentRoute.self) { route in
            switch route {
            case .listing:
                TournamentListingView()
            case .registration(let tournament):
                TournamentRegistrationView(tournament: tournament)
            case .details(let tournament):
                TournamentDetailsView(tournament: tournament)
            case .bracket(let tournament):
                BracketView(tournament: tournament, isHost: false)
            case .matchLobby(let tournament):
                TournamentMatchLobbyView(tournament: tournament)
            }
        }
    }
}
