//
//  TournamentDetailsView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Registration, progress and withdrawing for one tournament.
@MainActor
@Observable
final class TournamentDetailViewModel {
    private(set) var tournament: Tournament
    private(set) var isWorking = false
    var errorMessage: String?

    private let service: TournamentServiceProtocol

    init(tournament: Tournament, service: TournamentServiceProtocol? = nil) {
        self.tournament = tournament
        self.service = service ?? FirestoreTournamentService()
    }

    var isFull: Bool { tournament.registeredCount >= tournament.maxPlayers }

    func register() async -> Bool {
        isWorking = true
        defer { isWorking = false }
        do {
            tournament = try await service.register(for: tournament)
            // For the reminder 5 minutes before the start.
            await GameStartNotifier.shared.requestPermission()
            return true
        } catch let error as TournamentError {
            errorMessage = error.errorDescription
            return false
        } catch RoomJoinError.full {
            errorMessage = "This tournament is full."
            return false
        } catch {
            errorMessage = "Couldn't register. Check your connection."
            return false
        }
    }

    func withdraw() async {
        isWorking = true
        defer { isWorking = false }
        if let updated = try? await service.withdraw(from: tournament) {
            tournament = updated
            TournamentReminder.cancel(for: tournament)
        }
    }
}

// MARK: - Registration

struct TournamentRegistrationView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: TournamentDetailViewModel
    @State private var registered: Tournament?

    init(tournament: Tournament) {
        _model = State(initialValue: TournamentDetailViewModel(tournament: tournament))
    }

    // After registering, the details replace this screen in place.
    var body: some View {
        if let registered {
            TournamentDetailsView(tournament: registered)
        } else {
            registrationScreen
        }
    }

    private var registrationScreen: some View {
        @Bindable var model = model
        let tournament = model.tournament
        return RoomScreen(navigationTitle: tournament.name) {
            ScreenHeader(title: tournament.name,
                         subtitle: "\(tournament.categoryName) · by \(tournament.hostName)")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("\(tournament.scheduleText) ", systemImage: "calendar")
                    Label("\(tournament.maxPlayers) places · \(tournament.rounds) rounds", systemImage: "trophy")
                    Label(tournament.registrationText, systemImage: "person.3")
                    ProgressBarView(value: Double(tournament.registeredCount) / Double(max(tournament.maxPlayers, 1)))
                }
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Rules")
                InfoNote(text: "\(tournament.questionsPerRound) questions, \(tournament.timerSeconds)s each. If tied, the faster player wins. Be here in the first minute or you lose.",
                         icon: "list.bullet.clipboard")
                InfoNote(text: "Winner: badge + \(tournament.rewardXP) XP. Needs 2 players.",
                         icon: "medal")
            }

            VStack(spacing: MASpacing.sm) {
                if tournament.isRegistered {
                    Label("You're registered", systemImage: "checkmark.circle.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textCorrect)
                        .frame(maxWidth: .infinity)
                } else if !tournament.canEdit || tournament.startAt < .now {
                    InfoNote(text: "Already started. You can watch.", icon: "eye")
                    NavigationLink(value: TournamentRoute.bracket(tournament)) {
                        ButtonLabel(title: "Watch", icon: "square.grid.3x3")
                    }
                    .buttonStyle(.pressable)
                } else {
                    PrimaryButton(model.isWorking ? "Registering…" : "Register",
                                  icon: "person.badge.plus",
                                  isEnabled: !model.isWorking && !model.isFull) {
                        Task {
                            if await model.register() { registered = model.tournament }
                        }
                    }
                }
                SecondaryButton("Back", icon: "chevron.left") { dismiss() }
            }
        }
        .alert("Couldn't register", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

// MARK: - Details and progression

// The player's page for the whole tournament. Before the start it counts down,
// then it switches between their match and the live bracket by itself.
struct TournamentDetailsView: View {
    @Environment(SessionStore.self) private var session: SessionStore?
    let tournament: Tournament

    var body: some View {
        PlayerTournamentView(tournament: tournament, uid: session?.currentUser?.id)
    }
}

private struct PlayerTournamentView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var model: TournamentLiveModel
    @State private var showWithdraw = false
    // Set when the player becomes champion or is knocked out while the page is open.
    @State private var outcome: MatchOutcome?

    init(tournament: Tournament, uid: String?) {
        _model = State(initialValue: TournamentLiveModel(tournament: tournament, uid: uid))
    }

    var body: some View {
        Group {
            if model.isAnswering {
                TournamentPlayView(model: model)
            } else {
                overview
            }
        }
        .task {
            model.onXP = { session?.addXP($0) }
            await model.listen()
        }
        .task { await model.tick() }
        .onChange(of: model.isChampion) { _, isChampion in
            if isChampion { outcome = .won }
        }
        .onChange(of: model.isKnockedOut) { _, isOut in
            if isOut { outcome = .lost }
        }
        .overlay {
            if let outcome { ResultEffect(outcome: outcome).id(outcome) }
        }
        // The screen stays on, so nobody misses a round because the phone locked.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .alert("Tournament", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private var overview: some View {
        let tournament = model.tournament
        return ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                VStack(alignment: .leading, spacing: MASpacing.xl) {
                    ScreenHeader(title: tournament.name,
                                 subtitle: "by \(tournament.hostName) · \(tournament.questionsPerRound) questions · \(tournament.timerSeconds)s")
                    TournamentStatusCard(model: model)
                    LevelUpCard()
                }
                .padding(.horizontal, MASpacing.page)

                LiveBracket(model: model)

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    InfoNote(text: "Winner: badge + \(tournament.rewardXP) XP. If tied, the faster player wins.",
                             icon: "crown")
                    if model.state.phase == .upcoming && tournament.canWithdraw {
                        TextLink("Withdraw") { showWithdraw = true }
                            .frame(maxWidth: .infinity, minHeight: MASize.hitTarget)
                    }
                }
                .padding(.horizontal, MASpacing.page)
            }
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: 1040)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle(tournament.name)
        .sheet(isPresented: $showWithdraw) {
            WithdrawSheet(tournament: tournament) {
                Task {
                    await TournamentDetailViewModel(tournament: tournament).withdraw()
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Withdraw

struct WithdrawSheet: View {
    let tournament: Tournament
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Withdraw") {
                ScreenHeader(title: "Withdraw?",
                             subtitle: tournament.name)
                InfoNote(text: "After the start, leaving means you lose.",
                         icon: "exclamationmark.triangle", tint: Color.ma.textWarning)
                VStack(spacing: MASpacing.sm) {
                    DestructiveButton(title: "Withdraw", icon: "rectangle.portrait.and.arrow.forward") {
                        dismiss()
                        onConfirm()
                    }
                    SecondaryButton("Stay") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// Red filled button for confirm actions that can't be undone.
struct DestructiveButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    var body: some View {
        Button(role: .destructive, action: action) {
            ButtonLabel(title: title, icon: icon, style: .destructive)
        }
        .buttonStyle(.pressable)
    }
}

#Preview("Registration · dark") {
    NavigationStack {
        TournamentRegistrationView(tournament: SeedData.tournaments[1]).tournamentDestinations()
    }
    .preferredColorScheme(.dark)
}

#Preview("Details · light") {
    NavigationStack {
        TournamentDetailsView(tournament: SeedData.tournaments[0]).tournamentDestinations()
    }
    .preferredColorScheme(.light)
}
