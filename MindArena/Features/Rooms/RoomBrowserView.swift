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
    var searchText = "" {
        didSet { joinError = nil }
    }
    private(set) var isJoining = false
    private(set) var joinError: String?
    var joinedRoom: GameRoom?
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

    // Six letters or numbers can be a room code, also of a private room.
    var typedCode: String? {
        let code = searchText.uppercased().filter { !$0.isWhitespace }
        return code.count == 6 && code.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) } ? code : nil
    }

    func join() async {
        guard let code = typedCode, !isJoining else { return }
        isJoining = true
        defer { isJoining = false }
        do {
            joinedRoom = try await service.room(withCode: code)
        } catch let error as RoomJoinError {
            joinError = "\(error.errorDescription ?? ""). \(error.advice)"
        } catch {
            joinError = "We couldn't look for that room. Check your connection and try again."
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
        RoomScreen(navigationTitle: "Multiplayer", isWide: true) {
            ScreenHeader(contextLabel: "Player · Multiplayer",
                         title: "Find your next match")

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                MATextField(title: "Room code or name", text: $model.searchText,
                            placeholder: "e.g. K7PQ2M", icon: "magnifyingglass")
                    .submitLabel(.join)
                    .onSubmit { Task { await model.join() } }
                if let code = model.typedCode {
                    PrimaryButton(model.isJoining ? "Joining…" : "Join room \(code)", icon: "arrow.right.circle",
                                  isEnabled: !model.isJoining) {
                        Task { await model.join() }
                    }
                }
                if let error = model.joinError {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textError)
                }
            }

            FriendRoomSection()

            FilterChipBar(options: RoomFilter.allOptions, titleFor: \.title, selection: $model.filter)

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Open rooms", actionTitle: "Refresh") {
                    Task { await model.load() }
                }
                roomList
            }

        }
        .navigationDestination(item: $model.joinedRoom) { RoomLobbyView(room: $0) }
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
                           message: "Ask your host for the 6-character code, or pull down to refresh.")
        } else {
            CardGrid {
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

}

// Looks like our buttons, for links that can't use PrimaryButton.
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
        .frame(minHeight: MASize.buttonLarge)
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
