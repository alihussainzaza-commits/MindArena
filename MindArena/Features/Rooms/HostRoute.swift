//
//  HostRoute.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Screens the host can move through, from the dashboard to the results.
enum HostRoute: Hashable {
    case createRoom
    case lobby(GameRoom)
    case live(GameRoom)
    case results(GameRoom)
    case event(HostEventSummary)
}

// Holds the host's navigation path so screens deep in the flow can jump back
// to the dashboard (e.g. "Back to hosting hub").
@MainActor
@Observable
final class HostRouter {
    var path: [HostRoute] = []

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

// The Challenge Host's tab bar: Rooms · Events · Insights · Profile.
struct HostTabs: View {
    var body: some View {
        TabView {
            Tab("Rooms", systemImage: "square.grid.2x2") {
                HostRoomsTab()
            }
            Tab("Events", systemImage: "calendar") {
                NavigationStack { SectionPlaceholder(role: .challengeHost, title: "Events") }
            }
            Tab("Insights", systemImage: "chart.bar") {
                NavigationStack { SectionPlaceholder(role: .challengeHost, title: "Insights") }
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                NavigationStack { ProfileView(role: .challengeHost) }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(Color.ma.primary)
    }
}

// The Rooms tab with its own navigation stack.
struct HostRoomsTab: View {
    @State private var router = HostRouter()

    var body: some View {
        NavigationStack(path: $router.path) {
            HostDashboardView()
                .navigationDestination(for: HostRoute.self) { route in
                    switch route {
                    case .createRoom:
                        HostRoomSettingsView()
                    case .lobby(let room):
                        HostLobbyView(room: room)
                    case .live(let room):
                        LiveHostManagementView(room: room)
                    case .results(let room):
                        HostMatchResultsView(room: room)
                    case .event(let event):
                        SectionPlaceholder(role: .challengeHost, title: event.name)
                    }
                }
        }
        .environment(router)
    }
}
