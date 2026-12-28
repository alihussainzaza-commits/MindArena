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
            errorMessage = "You couldn't be registered. Check your connection and try again."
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
            ScreenHeader(contextLabel: "Player · \(tournament.name)",
                         title: "Your next big challenge",
                         subtitle: "\(tournament.categoryName) · Hosted by \(tournament.hostName)")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("\(tournament.scheduleText) · Your local time", systemImage: "calendar")
                    Label("\(tournament.maxPlayers) places · \(tournament.rounds) knockout rounds", systemImage: "trophy")
                    Label(tournament.registrationText, systemImage: "person.3")
                    ProgressBarView(value: Double(tournament.registeredCount) / Double(max(tournament.maxPlayers, 1)))
                }
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Know before you enter")
                InfoNote(text: "\(tournament.questionsPerRound) questions per round, \(tournament.timerSeconds) seconds each. Winners advance; ties use total answer time. The rounds start by themselves. Be on the tournament page at the start, or you lose the match.",
                         icon: "list.bullet.clipboard")
                InfoNote(text: "Champion: \(tournament.rewardBadge) badge +\(tournament.rewardXP) XP. It only starts if at least 2 players register.",
                         icon: "medal")
            }

            VStack(spacing: MASpacing.sm) {
                if tournament.isRegistered {
                    Label("You're registered", systemImage: "checkmark.circle.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textCorrect)
                        .frame(maxWidth: .infinity)
                } else if !tournament.canEdit || tournament.startAt < .now {
                    InfoNote(text: "This tournament has already started, but you can watch it.", icon: "eye")
                    NavigationLink(value: TournamentRoute.bracket(tournament)) {
                        ButtonLabel(title: "Watch the bracket", icon: "square.grid.3x3")
                    }
                    .buttonStyle(.plain)
                } else {
                    PrimaryButton(model.isWorking ? "Registering…" : "Register for \(tournament.name)",
                                  icon: "person.badge.plus",
                                  isEnabled: !model.isWorking && !model.isFull) {
                        Task {
                            if await model.register() { registered = model.tournament }
                        }
                    }
                }
                SecondaryButton("Back to tournaments", icon: "chevron.left") { dismiss() }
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
                    ScreenHeader(contextLabel: "Player · My tournament", title: tournament.name,
                                 subtitle: "Hosted by \(tournament.hostName) · \(tournament.questionsPerRound) questions, \(tournament.timerSeconds) sec each")
                    TournamentStatusCard(model: model)
                    LevelUpCard()
                }
                .padding(.horizontal, MASpacing.page)

                LiveBracket(model: model)

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    InfoNote(text: "Champion: \(tournament.rewardBadge) badge + \(tournament.rewardXP) XP. Ties are decided by total answer time.",
                             icon: "crown")
                    if model.state.phase == .upcoming && tournament.canWithdraw {
                        TextLink("Withdraw from tournament") { showWithdraw = true }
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
        .navigationTitle(tournament.name)
        .navigationBarTitleDisplayMode(.inline)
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
                ScreenHeader(contextLabel: "Player · \(tournament.name)",
                             title: "Withdraw from \(tournament.name)?",
                             subtitle: "Your place will become available")
                InfoNote(text: "You can withdraw until the tournament starts. After that, leaving a match means you lose it.",
                         icon: "exclamationmark.triangle", tint: Color.ma.textWarning)
                InfoNote(text: "Your previous completed results stay in history.", icon: "clock.arrow.circlepath")
                VStack(spacing: MASpacing.sm) {
                    DestructiveButton(title: "Confirm withdrawal", icon: "rectangle.portrait.and.arrow.forward") {
                        dismiss()
                        onConfirm()
                    }
                    SecondaryButton("Keep my registration") { dismiss() }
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
            HStack(spacing: MASpacing.sm) {
                if let icon { Image(systemName: icon) }
                Text(title).font(.headline)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: MASize.buttonLarge)
            .foregroundStyle(Color.ma.textOnPrimary)
            .background(Color.ma.wrong)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        }
        .buttonStyle(.plain)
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
