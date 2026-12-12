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
            CreatorTabs()
        case .challengeHost:
            HostTabs()
        case .admin:
            AdminTabs()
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
                NavigationStack { TournamentListingView().tournamentDestinations() }
            }
            Tab("Progress", systemImage: "chart.bar") {
                NavigationStack { ProgressHomeView().progressDestinations().botDestinations() }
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
    @State private var showCreateAccount = false

    var body: some View {
        if let code = session.guestRoomCode {
            NavigationStack {
                GuestRoomView(code: code) { session.signOut() }
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Button("Create account") { showCreateAccount = true }
                        }
                    }
            }
            .sheet(isPresented: $showCreateAccount) {
                GuestCreateAccountView()
            }
        } else {
            waitingView
        }
    }

    private var waitingView: some View {
        VStack(spacing: MASpacing.lg) {
            Spacer()
            EmptyStateView(icon: "hourglass",
                           title: "You're in",
                           message: "Waiting for the host to start the game.")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Create an account", icon: "person.badge.plus") {
                    showCreateAccount = true
                }
                SecondaryButton("Leave game", icon: "rectangle.portrait.and.arrow.forward") {
                    session.signOut()
                }
            }
            .padding(.horizontal, MASpacing.page)
            .frame(maxWidth: MASpacing.readableWidth)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .maScreenBackground()
        .sheet(isPresented: $showCreateAccount) {
            GuestCreateAccountView()
        }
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
