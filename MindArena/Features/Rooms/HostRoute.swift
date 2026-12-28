//
//  HostRoute.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Screens the host can move through, for rooms and for tournaments.
enum HostRoute: Hashable {
    case createRoom
    case createTournament
    case lobby(GameRoom)
    case live(GameRoom)
    case results(GameRoom)
    case event(Tournament)
    case registrations(Tournament)
    case bracket(Tournament)
    case editEvent(Tournament)
    case eventCancelled(Tournament, CancelReason)
    case rounds(Tournament)
}

// Holds the host's navigation path so screens deep in the flow can jump back
// to the start (e.g. "Back to hosting hub").
@MainActor
@Observable
final class HostRouter {
    var path: [HostRoute] = []
    // A player's own room, without the hosting hub.
    let isFriendRoom: Bool

    init(isFriendRoom: Bool = false) {
        self.isFriendRoom = isFriendRoom
    }

    func push(_ route: HostRoute) {
        path.append(route)
    }

    // Replaces the current screen, so going back skips it (lobby → live → results).
    func replaceTop(with route: HostRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    func popToRoot() {
        path.removeAll()
    }
}

extension View {
    // All the host screens, shared by the Rooms and Events tabs.
    func hostDestinations() -> some View {
        navigationDestination(for: HostRoute.self) { route in
            switch route {
            case .createRoom:
                CreateChallengeView(kind: .room)
            case .createTournament:
                CreateChallengeView(kind: .tournament)
            case .lobby(let room):
                HostLobbyView(room: room)
            case .live(let room):
                LiveHostManagementView(room: room)
            case .results(let room):
                HostMatchResultsView(room: room)
            case .event(let tournament):
                HostEventManagementView(tournament: tournament)
            case .registrations(let tournament):
                HostRegistrationsView(tournament: tournament)
            case .bracket(let tournament):
                BracketView(tournament: tournament, isHost: true)
            case .editEvent(let tournament):
                CreateTournamentView(editing: tournament)
            case .eventCancelled(let tournament, let reason):
                EventCancelledView(tournament: tournament, reason: reason)
            case .rounds(let tournament):
                HostRoundsView(tournament: tournament)
            }
        }
    }
}

// The Challenge Host's tab bar: Rooms · Events · Play · Profile.
struct HostTabs: View {
    @State private var roomsRouter = HostRouter()
    @State private var eventsRouter = HostRouter()

    var body: some View {
        TabView {
            Tab("Rooms", systemImage: "square.grid.2x2") {
                NavigationStack(path: $roomsRouter.path) {
                    HostDashboardView().hostDestinations()
                }
                .environment(roomsRouter)
            }
            Tab("Events", systemImage: "calendar") {
                NavigationStack(path: $eventsRouter.path) {
                    HostEventsView().hostDestinations()
                }
                .environment(eventsRouter)
            }
            // Hosts can also join other people's games.
            Tab("Play", systemImage: "gamecontroller") {
                NavigationStack { PlayerHomeView() }
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                NavigationStack { ProfileView(role: .challengeHost) }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(Color.ma.primary)
    }
}

// Lets a "Game room / Tournament" switch sit above the two setup forms.
struct CreateChallengeView: View {
    enum Kind: Hashable { case room, tournament }

    @State var kind: Kind

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                ScreenHeader(contextLabel: "Challenge Host · Event settings", title: "Set up a challenge")
                SegmentedTabs(options: [Kind.room, .tournament],
                              titleFor: { $0 == .room ? "Game room" : "Tournament" },
                              selection: $kind)
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.lg)
            .maReadableWidth()

            switch kind {
            case .room: HostRoomSettingsView()
            case .tournament: CreateTournamentView()
            }
        }
        .maScreenBackground()
        .navigationTitle("Create")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Create challenge · dark") {
    NavigationStack { CreateChallengeView(kind: .tournament) }
        .environment(HostRouter())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
