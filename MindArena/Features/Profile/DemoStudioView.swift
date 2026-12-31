//
//  DemoStudioView.swift
//  MindArena
//

import SwiftUI

@MainActor
@Observable
final class DemoStudioViewModel {
    private(set) var rooms: [GameRoom] = []
    private(set) var tournaments: [Tournament] = []
    private(set) var accounts: [AppUser] = []
    private(set) var isLoading = true
    private(set) var isWorking = false
    var accountID: String?
    // The result of the last action.
    private(set) var message: String?
    private(set) var hasFailed = false

    let service = DemoStudioService()

    var account: AppUser? { accounts.first { $0.id == accountID } }

    func load() async {
        do {
            rooms = try await service.rooms()
            tournaments = try await service.tournaments()
            accounts = try await service.accounts()
        } catch {
            show("Couldn't load everything. Pull to try again.", failed: true)
        }
        isLoading = false
    }

    // Runs an action, says how it went and loads everything again.
    func perform(_ action: () async throws -> String) async {
        guard !isWorking else { return }
        isWorking = true
        do {
            show(try await action(), failed: false)
            await load()
        } catch {
            show("That didn't work: \(error.localizedDescription)", failed: true)
        }
        isWorking = false
    }

    private func show(_ text: String, failed: Bool) {
        message = text
        hasFailed = failed
    }
}

// Admin only. Everything that is hard to show with a few people: full rooms and
// tournaments, and an account that is about to level up or get a badge.
struct DemoStudioView: View {
    @State private var model = DemoStudioViewModel()
    @State private var confirmsRemoval = false
    private let director = DemoDirector.shared

    var body: some View {
        RoomScreen(navigationTitle: "Demo mode") {
            ScreenHeader(title: "Demo mode", subtitle: "Fill games with demo players")

            if let message = model.message {
                InfoNote(text: message, icon: model.hasFailed ? "xmark.circle.fill" : "checkmark.circle.fill",
                         tint: model.hasFailed ? Color.ma.textError : Color.ma.textCorrect)
            }

            switches

            if model.isLoading {
                LoadingView()
            } else {
                tournaments
                rooms
                accountSection
                SecondaryButton("Remove waiting demo players", icon: "trash") { confirmsRemoval = true }
                    .disabled(model.isWorking)
            }
        }
        .task { await model.load() }
        .refreshable { await model.load() }
        .confirmationDialog("Remove demo players?", isPresented: $confirmsRemoval, titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                Task { await model.perform { "Removed \(try await model.service.removeDemoPlayers()) demo players." } }
            }
        } message: {
            Text("From every lobby and tournament that hasn't started.")
        }
    }

    // MARK: Switches

    private var switches: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                toggle("Demo mode", "Hosts can add demo players too. Keep it on during the demo.", \.isOn)
                if director.settings.isOn {
                    toggle("Real players win more", "Demo players make more mistakes against real people.", \.realPlayersWin)
                    toggle("Fast answers", "Demo players answer in 3 to 5 seconds.", \.fastAnswers)
                }
            }
        }
    }

    private func toggle(_ title: String, _ detail: String, _ key: WritableKeyPath<DemoSettings, Bool>) -> some View {
        Toggle(isOn: Binding(get: { director.settings[keyPath: key] }, set: { value in
            var changed = director.settings
            changed[keyPath: key] = value
            Task { await model.perform {
                try await director.save(changed)
                return "\(title) is \(value ? "on" : "off")."
            } }
        })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text(detail)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .tint(Color.ma.primary)
    }

    // MARK: Games

    private var tournaments: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Tournaments", actionTitle: "Refresh") { Task { await model.load() } }
            if !director.settings.isOn {
                InfoNote(text: "Turn on Demo mode first. Without it, demo players don't play.", icon: "power")
            } else if model.tournaments.isEmpty {
                EmptyStateView(icon: "trophy", title: "No upcoming tournaments", message: "Create one as a Challenge Host.")
            } else {
                ForEach(model.tournaments) { event in
                    CardView {
                        VStack(alignment: .leading, spacing: MASpacing.md) {
                            title(event.name, "\(event.registrationText) · \(event.scheduleText)")
                            DemoEventControls(tournament: event, isInCard: true) { await model.load() }
                        }
                    }
                }
            }
        }
    }

    private var rooms: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Rooms waiting")
            if model.rooms.isEmpty {
                EmptyStateView(icon: "door.left.hand.open", title: "No open lobbies", message: "Create a room first.")
            } else {
                ForEach(model.rooms) { room in
                    CardView {
                        VStack(alignment: .leading, spacing: MASpacing.md) {
                            title(room.name, "\(room.code) · by \(room.hostName) · \(room.players.count) of \(room.maxPlayers) players")
                            DemoFillButton(free: room.maxPlayers - room.players.count, isInCard: true) { count in
                                try await FirestoreRoomService().addDemoPlayers(count, to: room)
                                await model.load()
                            }
                        }
                    }
                }
            }
        }
    }

    private func title(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text(detail)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Account

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            RoomSectionHeader(title: "Get an account ready")
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.md) {
                    Text("Do this before signing in to that account. It changes its real XP and badges.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    Picker("Account", selection: $model.accountID) {
                        Text("Choose an account").tag(String?.none)
                        ForEach(model.accounts) { Text("\($0.displayName) · level \($0.level)").tag(Optional($0.id)) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.ma.textLink)
                    if let account = model.account {
                        Text(account.email)
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                        SecondaryButton("One game from the next level", icon: "star", isInCard: true) {
                            Task { await model.perform {
                                try await model.service.almostLevelUp(account)
                                return "\(account.displayName) levels up after the next game that gives XP."
                            } }
                        }
                        .disabled(model.isWorking || DemoStudioService.xpBeforeNextLevel(totalXP: account.totalXP) == nil)
                        SecondaryButton("One step from 6 badges", icon: "medal", isInCard: true) {
                            Task { await model.perform {
                                try await model.service.almostBadges(account)
                                return "\(account.displayName) is one step from \(DemoStudioService.slowBadges.map(\.title).joined(separator: ", "))."
                            } }
                        }
                        .disabled(model.isWorking)
                    }
                }
            }
        }
    }
}

#Preview("Demo mode · light") {
    NavigationStack { DemoStudioView() }
        .preferredColorScheme(.light)
}

#Preview("Demo mode · dark") {
    NavigationStack { DemoStudioView() }
        .task { try? await DemoDirector.shared.save(DemoSettings(isOn: true)) }
        .preferredColorScheme(.dark)
}
