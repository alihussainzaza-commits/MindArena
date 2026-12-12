//
//  RoomBrowserView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Which rooms the browser shows: all of them, or one category.
enum RoomFilter: Hashable {
    case all
    case category(CategoryToken)

    var title: String {
        switch self {
        case .all: "All rooms"
        case .category(let token):
            SeedData.categories.first { $0.token == token }?.name ?? token.rawValue.capitalized
        }
    }

    static var allOptions: [RoomFilter] {
        [.all] + SeedData.categories.map { .category($0.token) }
    }
}

// Loads the open rooms and applies the search and category filter.
@MainActor
@Observable
final class RoomBrowserViewModel {
    private(set) var rooms: [GameRoom] = []
    private(set) var isLoading = false
    var searchText = ""
    var filter: RoomFilter = .all

    private let service: RoomServiceProtocol

    init(service: RoomServiceProtocol? = nil) {
        self.service = service ?? FirestoreRoomService()
    }

    // Rooms matching the filter tab and the search box (name or code).
    var visibleRooms: [GameRoom] {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        return rooms.filter { room in
            let matchesFilter: Bool
            switch filter {
            case .all: matchesFilter = true
            case .category(let token): matchesFilter = room.category == token
            }
            let matchesSearch = query.isEmpty
                || room.name.localizedCaseInsensitiveContains(query)
                || room.code.localizedCaseInsensitiveContains(query)
            return matchesFilter && matchesSearch
        }
    }

    func load() async {
        isLoading = true
        rooms = await service.openRooms()
        isLoading = false
    }
}

struct RoomBrowserView: View {
    @State private var model = RoomBrowserViewModel()

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Multiplayer") {
            ScreenHeader(contextLabel: "Player · Multiplayer",
                         title: "Find your next match")

            MATextField(title: "Search rooms", text: $model.searchText,
                        placeholder: "Search by room name or code", icon: "magnifyingglass")

            FilterChipBar(options: RoomFilter.allOptions, titleFor: \.title, selection: $model.filter)

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Open rooms", actionTitle: "Refresh") {
                    Task { await model.load() }
                }
                roomList
            }

            privateRoomSection
        }
        .task { await model.load() }
        .refreshable { await model.load() }
    }

    @ViewBuilder
    private var roomList: some View {
        if model.isLoading && model.rooms.isEmpty {
            ProgressView("Loading rooms…")
                .frame(maxWidth: .infinity)
                .padding(MASpacing.xl)
        } else if model.visibleRooms.isEmpty {
            EmptyStateView(icon: "magnifyingglass",
                           title: "No open rooms",
                           message: "Try another category or search, or enter a room code.")
        } else {
            LazyVStack(spacing: MASpacing.md) {
                ForEach(model.visibleRooms) { room in
                    NavigationLink(value: RoomRoute.lobby(room)) {
                        RoomCard(room: room)
                    }
                    .buttonStyle(.plain)
                    .disabled(room.isFull)
                    .accessibilityHint(room.isFull ? "" : "Opens the room lobby")
                }
            }
        }
    }

    private var privateRoomSection: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Private room entry")
            NavigationLink(value: RoomRoute.joinCode) {
                ButtonLabel(title: "Enter room code", icon: "number", style: .secondary)
            }
            .buttonStyle(.plain)
            ShareLink(item: "Join me for a quiz on MindArena! Open the app and tap Multiplayer to find my room.") {
                ButtonLabel(title: "Invite friends", icon: "person.badge.plus", style: .secondary)
            }
            .buttonStyle(.plain)
            InfoNote(text: "Private room? Ask your host for an invite code.", icon: "lock")
        }
    }
}

// Looks like PrimaryButton / SecondaryButton, for use inside NavigationLink and ShareLink.
struct ButtonLabel: View {
    enum Style { case primary, secondary }

    let title: String
    var icon: String?
    var style: Style = .primary

    var body: some View {
        HStack(spacing: MASpacing.sm) {
            if let icon {
                Image(systemName: icon)
            }
            Text(title)
                .font(.headline)
        }
        .frame(maxWidth: .infinity)
        .frame(height: MASize.buttonLarge)
        .foregroundStyle(style == .primary ? Color.ma.textOnPrimary : Color.ma.textPrimary)
        .background(style == .primary ? Color.ma.primary : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(style == .primary ? Color.clear : Color.ma.borderInk, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

#Preview("Room browser · dark") {
    NavigationStack {
        RoomBrowserView()
            .roomDestinations()
    }
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Room browser · light") {
    NavigationStack {
        RoomBrowserView()
            .roomDestinations()
    }
    .environment(SessionStore())
    .preferredColorScheme(.light)
}
