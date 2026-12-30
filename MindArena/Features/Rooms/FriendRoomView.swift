//
//  FriendRoomView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The row in the room list where a player opens their own room, public or invite only.
// Hosts don't see it, they have the Rooms tab.
struct FriendRoomSection: View {
    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var openRoom: GameRoom?
    @State private var isShown = false

    private var user: AppUser? { session?.currentUser }

    var body: some View {
        Group {
            if let user, user.role == .player || user.role == .quizCreator {
                if user.has(.quickLearner) {
                    Button { isShown = true } label: {
                        ListRow(title: openRoom == nil ? "Your own room" : "Back to \(openRoom?.name ?? "your room")",
                                detail: openRoom.map { "\($0.code) is still open" }
                                    ?? "Up to \(FriendRoom.playerLimits(atLevel: user.level).last ?? 4) players",
                                icon: "person.2.badge.plus", tint: Color.ma.language,
                                trailing: openRoom == nil ? "Create" : "Open")
                    }
                    .buttonStyle(.pressable)
                } else {
                    LockedRow(reward: .quickLearner)
                }
            }
        }
        .task { await findOpenRoom() }
        .fullScreenCover(isPresented: $isShown, onDismiss: { Task { await findOpenRoom() } }) {
            FriendRoomFlow(openRoom: openRoom)
                .environment(\.tabBarSpace, 0)
        }
    }

    // A room the player left open, so it isn't lost.
    private func findOpenRoom() async {
        let service = FirestoreRoomService()
        guard service.syncsLive, user?.role == .player || user?.role == .quizCreator else { return }
        openRoom = await service.hostDashboard().liveRoom
    }
}

// Create, lobby, game and results. It uses the host's screens, and closes at the end.
struct FriendRoomFlow: View {
    @Environment(\.dismiss) private var dismiss
    @State private var router: HostRouter

    init(openRoom: GameRoom? = nil) {
        let router = HostRouter(isFriendRoom: true)
        if let openRoom { router.push(openRoom.status == .lobby ? .lobby(openRoom) : .live(openRoom)) }
        _router = State(initialValue: router)
    }

    var body: some View {
        NavigationStack(path: $router.path) {
            HostRoomSettingsView()
                .maScreenBackground()
                .screenTitle("Your own room", always: true)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
                .hostDestinations()
        }
        .environment(router)
        // Leaving the lobby or the results goes back to the room list.
        .onChange(of: router.path.isEmpty) { _, isEmpty in
            if isEmpty { dismiss() }
        }
    }
}

#Preview("Friend room · level 3") {
    FriendRoomFlow()
        .environment({
            let store = SessionStore()
            var user = SeedData.player
            user.level = 3
            store.debugSignIn(as: user)
            return store
        }())
        .preferredColorScheme(.light)
}

#Preview("Friend room · level 9") {
    FriendRoomFlow()
        .environment({
            let store = SessionStore()
            var user = SeedData.player
            user.level = 9
            store.debugSignIn(as: user)
            return store
        }())
        .preferredColorScheme(.dark)
}
