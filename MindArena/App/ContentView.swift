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
            .safeAreaInset(edge: .top) {
                if let role = session.grantedRole { newRoleBanner(role) }
            }
            .fullScreenCover(item: $session.justRequestedRole) { role in
                RolePendingView(requestedRole: role) {
                    session.justRequestedRole = nil
                }
            }
    }

    // Each role only ever gets its own screens. Someone who joined as a guest
    // stays in their room until they leave it, even after making an account.
    @ViewBuilder
    private var home: some View {
        if session.guestRoomCode != nil {
            GuestLobbyView()
        } else {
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

    private func newRoleBanner(_ role: UserRole) -> some View {
        HStack(spacing: MASpacing.md) {
            Label("You're now a \(role.displayName)", systemImage: "checkmark.seal.fill")
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Spacer()
            Button("Open dashboard") { session.openGrantedRole() }
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textLink)
                .frame(minHeight: MASize.hitTarget)
        }
        .padding(.horizontal, MASpacing.page)
        .background(Color.ma.bgSelected)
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
                GuestRoomView(code: code) { session.leaveGuestRoom() }
                    .toolbar {
                        if session.role == .guest {
                            ToolbarItem(placement: .primaryAction) {
                                Button("Create account") { showCreateAccount = true }
                            }
                        }
                    }
            }
            .sheet(isPresented: $showCreateAccount) {
                GuestCreateAccountView()
            }
        } else {
            noRoomView
        }
    }

    // Only for a guest whose room code isn't on this phone any more.
    private var noRoomView: some View {
        VStack(spacing: MASpacing.lg) {
            Spacer()
            EmptyStateView(icon: "door.left.hand.open",
                           title: "You're not in a room",
                           message: "Leave and enter a game code to join again, or create an account.")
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
