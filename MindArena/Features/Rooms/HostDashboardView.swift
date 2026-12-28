//
//  HostDashboardView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Loads the numbers, live game and upcoming events for the host's hub.
@MainActor
@Observable
final class HostDashboardViewModel {
    private(set) var dashboard: HostDashboard?

    private let service: RoomServiceProtocol

    init(service: RoomServiceProtocol? = nil) {
        self.service = service ?? FirestoreRoomService()
    }

    func load() async {
        dashboard = await service.hostDashboard()
    }
}

struct HostDashboardView: View {
    @Environment(SessionStore.self) private var session
    @Environment(HostRouter.self) private var router
    @State private var model = HostDashboardViewModel()

    private var hostName: String { session.currentUser?.displayName ?? SeedData.challengeHost.displayName }

    var body: some View {
        RoomScreen(navigationTitle: "Rooms", isWide: true) {
            ScreenHeader(contextLabel: "Challenge Host · \(hostName)",
                         title: "Your hosting hub",
                         subtitle: "Bring players together. Set the rules, launch matches, and keep competitions running.")

            if let dashboard = model.dashboard {
                AdaptiveStack {
                    MetricTile(value: "\(dashboard.liveGames)", label: "Live game", icon: "play.fill")
                    MetricTile(value: "\(dashboard.scheduledEvents)", label: "Scheduled", icon: "calendar")
                    MetricTile(value: "\(dashboard.playersToday)", label: "Players today", icon: "person.2")
                }

                AdaptiveStack(spacing: MASpacing.sm) {
                    PrimaryButton("New game", icon: "plus") { router.push(.createRoom) }
                    SecondaryButton("New tournament", icon: "trophy") { router.push(.createTournament) }
                }

                if let live = dashboard.liveRoom {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        RoomSectionHeader(title: live.status == .lobby ? "Open lobby" : "Live now")
                        liveCard(live, question: dashboard.liveQuestion)
                    }
                }

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Upcoming events")
                    if dashboard.upcoming.isEmpty {
                        EmptyStateView(icon: "calendar", title: "No upcoming events",
                                       message: "Create a tournament and it will appear here.")
                    }
                    CardGrid {
                        ForEach(dashboard.upcoming) { event in
                            Button {
                                router.push(.event(event))
                            } label: {
                                ListRow(title: event.name,
                                        detail: "\(event.scheduleText) · \(event.registrationText)",
                                        icon: "trophy", tint: Color.ma.general, trailing: "Manage")
                            }
                            .buttonStyle(.pressable)
                        }
                    }
                }
            } else {
                ProgressView("Loading your hub…")
                    .frame(maxWidth: .infinity)
            }
        }
        .task(id: router.path.count) {
            if router.path.isEmpty { await model.load() }
        }
        .refreshable { await model.load() }
    }

    private func liveCard(_ room: GameRoom, question: Int) -> some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(spacing: MASpacing.md) {
                    CategoryIconTile(category: room.category)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(room.name)
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text(room.status == .lobby
                             ? "Room \(room.code) · Waiting to start · \(room.players.count) players"
                             : "Room \(room.code) · Question \(question) of \(room.questionCount) · \(room.players.count) players")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    Spacer()
                    Label(room.status == .lobby ? "Lobby" : "Live",
                          systemImage: room.status == .lobby ? "person.2" : "dot.radiowaves.left.and.right")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textCorrect)
                }
                // A room still in its lobby goes back to the lobby, not the live controls.
                if room.status == .lobby {
                    SecondaryButton("Open lobby", icon: "person.2") {
                        router.push(.lobby(room))
                    }
                } else {
                    SecondaryButton("Manage live game", icon: "slider.horizontal.3") {
                        router.push(.live(room))
                    }
                }
            }
        }
    }
}

#Preview("Host dashboard · dark") {
    NavigationStack { HostDashboardView().hostDestinations() }
        .environment(HostRouter())
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.challengeHost)
            return store
        }())
        .preferredColorScheme(.dark)
}

#Preview("Host tabs · light") {
    HostTabs()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.challengeHost)
            return store
        }())
        .preferredColorScheme(.light)
}
