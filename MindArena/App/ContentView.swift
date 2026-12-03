//
//  ContentView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Decides what to show first: the splash while loading, the welcome screen when
// signed out, or the home screen for the signed-in user's role.
struct ContentView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        switch session.phase {
        case .launching:
            SplashView()
                .task { await session.bootstrap() }
        case .signedOut:
            WelcomeView()
        case .signedIn:
            RoleHomeView()
        }
    }
}

// Picks the right home for the user's role, and shows the "request sent" screen
// once after signing up as a creator or host.
struct RoleHomeView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        @Bindable var session = session
        home
            .fullScreenCover(item: $session.justRequestedRole) { role in
                RolePendingView(requestedRole: role) {
                    session.justRequestedRole = nil
                }
            }
    }

    @ViewBuilder
    private var home: some View {
        switch session.role {
        case .player:
            PlayerTabs()
        case .quizCreator:
            RoleTabsScaffold(role: .quizCreator,
                             tabs: [.init("Quizzes", "list.clipboard"),
                                    .init("Events", "calendar"),
                                    .init("Insights", "chart.bar")])
        case .challengeHost:
            RoleTabsScaffold(role: .challengeHost,
                             tabs: [.init("Rooms", "square.grid.2x2"),
                                    .init("Events", "calendar"),
                                    .init("Insights", "chart.bar")])
        case .admin:
            RoleTabsScaffold(role: .admin,
                             tabs: [.init("Review", "checkmark.shield"),
                                    .init("Reports", "flag"),
                                    .init("Activity", "chart.bar")])
        case .guest:
            GuestLobbyView()
        }
    }
}

// MARK: - Player tab bar

struct PlayerTabs: View {
    var body: some View {
        TabView {
            Tab("Play", systemImage: "square.grid.2x2") {
                NavigationStack { PlayerHomeView() }
            }
            Tab("Tournaments", systemImage: "trophy") {
                NavigationStack { SectionPlaceholder(role: .player, title: "Tournaments") }
            }
            Tab("Progress", systemImage: "chart.bar") {
                NavigationStack { SectionPlaceholder(role: .player, title: "Progress") }
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                NavigationStack { ProfileView(role: .player) }
            }
        }
        // Turns into a sidebar on iPad.
        .tabViewStyle(.sidebarAdaptable)
        .tint(Color.ma.primary)
    }
}

// MARK: - Tab bar for the other roles

struct RoleTabDef: Identifiable {
    let id = UUID()
    let title: String
    let icon: String
    init(_ title: String, _ icon: String) {
        self.title = title
        self.icon = icon
    }
}

struct RoleTabsScaffold: View {
    let role: UserRole
    let tabs: [RoleTabDef]

    var body: some View {
        TabView {
            ForEach(tabs) { tab in
                Tab(tab.title, systemImage: tab.icon) {
                    NavigationStack {
                        SectionPlaceholder(role: role, title: tab.title)
                    }
                }
            }
            Tab("Profile", systemImage: "person.crop.circle") {
                NavigationStack { ProfileView(role: role) }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(Color.ma.primary)
    }
}

// MARK: - Empty sections

// Shown for sections that don't have any content to display yet.
struct SectionPlaceholder: View {
    let role: UserRole
    let title: String

    var body: some View {
        VStack {
            ScreenHeader(contextLabel: "\(role.displayName) · \(title)", title: title)
                .padding(MASpacing.page)
            Spacer()
            EmptyStateView(icon: "tray",
                           title: "Nothing here yet",
                           message: "Content for this section will appear here.")
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .maScreenBackground()
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Where a guest waits after joining a room with a code.
struct GuestLobbyView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(spacing: MASpacing.lg) {
            Spacer()
            EmptyStateView(icon: "hourglass",
                           title: "You're in",
                           message: "Waiting for the host to start the game.")
            SecondaryButton("Leave game", icon: "rectangle.portrait.and.arrow.forward") {
                session.signOut()
            }
            .padding(.horizontal, MASpacing.page)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .maScreenBackground()
    }
}

#Preview("Player") {
    ContentView()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.player)
            return store
        }())
}
