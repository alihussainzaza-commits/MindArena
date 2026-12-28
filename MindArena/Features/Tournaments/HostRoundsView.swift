//
//  HostRoundsView.swift
//  MindArena
//
//  Created by Ali Hussain on 15/12/2026.
//

import SwiftUI

// The host follows the tournament here. The rounds start by themselves, and the
// host can still remove players or cancel the event.
struct HostRoundsView: View {
    let tournament: Tournament
    @Environment(SessionStore.self) private var session: SessionStore?

    var body: some View {
        if tournament.isRegistered {
            // A host who plays gets the player's page.
            TournamentDetailsView(tournament: tournament)
        } else {
            HostLiveView(tournament: tournament, uid: session?.currentUser?.id)
        }
    }
}

private struct HostLiveView: View {
    @Environment(HostRouter.self) private var router
    @State private var model: TournamentLiveModel

    init(tournament: Tournament, uid: String?) {
        _model = State(initialValue: TournamentLiveModel(tournament: tournament, uid: uid, isPlayer: false))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                VStack(alignment: .leading, spacing: MASpacing.xl) {
                    ScreenHeader(contextLabel: "Challenge Host · Tournament", title: model.tournament.name,
                                 subtitle: "\(model.tournament.registrationText) · each round takes up to \(model.tournament.schedule.roundMinutes) min")
                    TournamentStatusCard(model: model)
                }
                .padding(.horizontal, MASpacing.page)

                LiveBracket(model: model)

                SecondaryButton("Manage players", icon: "person.3") {
                    router.push(.registrations(model.tournament))
                }
                .padding(.horizontal, MASpacing.page)
            }
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: 1040)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Tournament")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.listen() }
        .task { await model.tick() }
    }
}

#Preview("Host live · dark") {
    NavigationStack { HostRoundsView(tournament: SeedData.tournaments[0]) }
        .environment(HostRouter())
        .preferredColorScheme(.dark)
}

#Preview("Host live · light") {
    NavigationStack { HostRoundsView(tournament: SeedData.tournaments[0]) }
        .environment(HostRouter())
        .preferredColorScheme(.light)
}
