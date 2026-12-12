//
//  TournamentListingView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// The three tabs on the tournament list.
enum TournamentTab: Hashable, CaseIterable {
    case upcoming, myEvents, completed

    var title: String {
        switch self {
        case .upcoming: "Upcoming"
        case .myEvents: "My events"
        case .completed: "Completed"
        }
    }
}

// Loads the tournaments and splits them by tab.
@MainActor
@Observable
final class TournamentListViewModel {
    private(set) var tournaments: [Tournament] = []
    private(set) var isLoading = false
    var tab: TournamentTab = .upcoming

    private let service: TournamentServiceProtocol

    init(service: TournamentServiceProtocol? = nil) {
        self.service = service ?? FirestoreTournamentService()
    }

    var visible: [Tournament] {
        switch tab {
        case .upcoming:
            tournaments.filter { $0.status == .registrationOpen || $0.status == .scheduled }
        case .myEvents:
            tournaments.filter { $0.isRegistered && $0.status != .completed }
        case .completed:
            tournaments.filter { $0.status == .completed }
        }
    }

    func load() async {
        isLoading = true
        tournaments = await service.tournaments()
        isLoading = false
    }
}

struct TournamentListingView: View {
    @State private var model = TournamentListViewModel()

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Tournaments") {
            ScreenHeader(contextLabel: "Player · Tournaments", title: "Play for the title")

            SegmentedTabs(options: TournamentTab.allCases, titleFor: \.title, selection: $model.tab)

            if model.isLoading && model.tournaments.isEmpty {
                ProgressView("Loading tournaments…")
                    .frame(maxWidth: .infinity)
            } else if let featured = model.visible.first {
                featuredCard(featured)

                let others = Array(model.visible.dropFirst())
                if !others.isEmpty {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        RoomSectionHeader(title: "More to compete in")
                        VStack(spacing: MASpacing.sm) {
                            ForEach(others) { tournament in
                                NavigationLink(value: route(for: tournament)) {
                                    ListRow(title: tournament.name,
                                            detail: "\(tournament.categoryName) · \(tournament.scheduleText) · \(tournament.rounds) rounds",
                                            icon: "trophy", tint: tournament.category.color,
                                            trailing: "View details")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            } else {
                EmptyStateView(icon: "trophy", title: emptyTitle,
                               message: "Check Upcoming for tournaments you can join.")
            }

            InfoNote(text: "All event times are shown in your local timezone.", icon: "clock")
        }
        .task { await model.load() }
        .refreshable { await model.load() }
    }

    private var emptyTitle: String {
        switch model.tab {
        case .upcoming: "No upcoming tournaments"
        case .myEvents: "You haven't registered yet"
        case .completed: "No completed tournaments"
        }
    }

    // Registered players go straight to their progress; others see the registration page.
    private func route(for tournament: Tournament) -> TournamentRoute {
        tournament.isRegistered ? .details(tournament) : .registration(tournament)
    }

    private func featuredCard(_ tournament: Tournament) -> some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(alignment: .top, spacing: MASpacing.md) {
                    CategoryIconTile(category: tournament.category, size: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(tournament.name)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Color.ma.textPrimary)
                        Text("\(tournament.categoryName) · Hosted by \(tournament.hostName)")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    Spacer()
                    if tournament.isRegistered {
                        Label("Registered", systemImage: "checkmark.circle.fill")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(Color.ma.correct)
                    }
                }
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label(tournament.scheduleText, systemImage: "calendar")
                    Label("Knockout · \(tournament.rounds) rounds · \(tournament.registrationText)", systemImage: "person.3")
                    Label("Win the \(tournament.rewardBadge) badge + \(tournament.rewardXP) XP", systemImage: "medal")
                }
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textPrimary)

                NavigationLink(value: route(for: tournament)) {
                    ButtonLabel(title: "View tournament", icon: "trophy")
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview("Tournaments · dark") {
    NavigationStack {
        TournamentListingView().tournamentDestinations()
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Tournaments · light") {
    NavigationStack {
        TournamentListingView().tournamentDestinations()
    }
    .environment(SessionStore())
    .preferredColorScheme(.light)
}
