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
    // Only on a fresh start. Coming back from the background keeps this false.
    @State private var showsSplash = true
    // The first screen is made behind the splash, so Atlas can fly to his place on it.
    @State private var isScreenBuilt = false
    @Environment(AtlasDirector.self) private var atlas: AtlasDirector?

    var body: some View {
        ZStack {
            if isScreenBuilt {
                screen
                    // No touches and no VoiceOver until the splash is gone.
                    .allowsHitTesting(!showsSplash)
                    .accessibilityHidden(showsSplash)
            }
            if showsSplash {
                SplashView(isReady: session.phase != .launching,
                           atlasPlace: { atlas?.place },
                           onLanded: { isScreenBuilt = true },
                           onFinish: finishSplash)
                    .transition(.opacity)
            }
        }
        // Starts straight away, while the animation plays.
        .task { await session.bootstrap() }
    }

    private func finishSplash(withFade isFade: Bool) {
        if isFade {
            withFade { showsSplash = false }
        } else {
            showsSplash = false
        }
        atlas?.arrived()
    }

    @ViewBuilder
    private var screen: some View {
        switch session.phase {
        case .launching:
            EmptyView()
        case .signedOut:
            WelcomeView()
        case .signedIn:
            RoleHomeView()
        }
    }
}

// Picks the right home for the user's role, and shows the "request sent" screen
// once after applying to be a creator or host.
struct RoleHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AtlasDirector.self) private var atlas: AtlasDirector?

    // First name only, so it fits.
    private var firstName: String {
        session.currentUser?.displayName.split(separator: " ").first.map(String.init) ?? "player"
    }

    // After the "request sent" screen, and not while a guest is still in a room.
    private var showsWelcome: Bool {
        session.isNewPlayer && session.justRequestedRole == nil && session.guestRoomCode == nil
    }

    var body: some View {
        @Bindable var session = session
        home
            .safeAreaInset(edge: .top) {
                if let role = session.grantedRole { newRoleBanner(role) }
            }
            .overlay {
                if showsWelcome {
                    NewPlayerWelcomeView(name: firstName) {
                        withFade { session.finishWelcome() }
                        atlas?.welcomed(name: firstName)
                    }
                    .transition(.opacity)
                }
            }
            // Plays for the demo players while the admin has Demo mode on.
            .task(id: session.currentUser?.id) { await DemoDirector.shared.run() }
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
            Button("Open") { session.openGrantedRole() }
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
        MATabView([
            MATab("Play", icon: "gamecontroller") { PlayerHomeView() },
            MATab("Tournaments", icon: "trophy") {
                NavigationStack { TournamentListingView().tournamentDestinations() }
            },
            MATab("Progress", icon: "chart.bar") {
                NavigationStack { ProgressHomeView().progressDestinations().botDestinations() }
            },
            MATab("Profile", icon: "person") {
                NavigationStack { ProfileView(role: .player) }
            }
        ])
    }
}

// MARK: - Guest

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
                           message: "Join again with a code, or create an account.")
            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Create account", icon: "person.badge.plus") {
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
