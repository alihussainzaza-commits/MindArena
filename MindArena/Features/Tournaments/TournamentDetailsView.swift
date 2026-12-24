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
    private(set) var rounds: [TournamentRoundStep] = []
    private(set) var isWorking = false
    var errorMessage: String?

    private let service: TournamentServiceProtocol

    init(tournament: Tournament, service: TournamentServiceProtocol? = nil) {
        self.tournament = tournament
        self.service = service ?? FirestoreTournamentService()
    }

    var isFull: Bool { tournament.registeredCount >= tournament.maxPlayers }

    func loadProgress() async {
        tournament = await service.refresh(tournament)
        rounds = await service.progression(for: tournament)
    }

    func register() async -> Bool {
        isWorking = true
        defer { isWorking = false }
        do {
            tournament = try await service.register(for: tournament)
            return true
        } catch {
            errorMessage = "This tournament is full."
            return false
        }
    }

    func checkIn() async {
        isWorking = true
        defer { isWorking = false }
        do {
            tournament = try await service.checkIn(to: tournament)
        } catch {
            errorMessage = "You couldn't be checked in. Check your connection and try again."
        }
    }

    func withdraw() async {
        isWorking = true
        defer { isWorking = false }
        if let updated = try? await service.withdraw(from: tournament) {
            tournament = updated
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

    // After registering, the details replace this screen in place. Pushing them with
    // navigationDestination(item:) put the match lobby underneath, so "Join next match
    // lobby" looked like it did nothing.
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
                InfoNote(text: "\(tournament.questionsPerRound) questions per round, \(tournament.timerSeconds) seconds each. Winners advance; ties use total answer time. Check in before your match or receive a no-show loss.",
                         icon: "list.bullet.clipboard")
                InfoNote(text: "Champion: \(tournament.rewardBadge) badge +\(tournament.rewardXP) XP. If fewer than 2 players register, the host cancels and notifies everyone.",
                         icon: "medal")
            }

            VStack(spacing: MASpacing.sm) {
                if tournament.isRegistered {
                    Label("You're registered", systemImage: "checkmark.circle.fill")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textCorrect)
                        .frame(maxWidth: .infinity)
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

struct TournamentDetailsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model: TournamentDetailViewModel
    @State private var showWithdraw = false

    init(tournament: Tournament) {
        _model = State(initialValue: TournamentDetailViewModel(tournament: tournament))
    }

    var body: some View {
        let tournament = model.tournament
        RoomScreen(navigationTitle: tournament.name, isWide: true) {
            ScreenHeader(contextLabel: "Player · My tournament", title: tournament.name,
                         subtitle: "Road to the crown.")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label("Host: \(tournament.hostName) · \(tournament.maxPlayers) players", systemImage: "person")
                    Label(tournament.scheduleText, systemImage: "calendar")
                    Label("\(tournament.questionsPerRound) questions per round · \(tournament.timerSeconds) sec each", systemImage: "clock")
                }
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textPrimary)
            }

            SideBySide {
                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Your path to the final")
                    VStack(spacing: MASpacing.sm) {
                        ForEach(model.rounds) { RoundStepRow(step: $0) }
                    }
                }
            } trailing: {
                InfoNote(text: "Champion rewards: \(tournament.rewardBadge) badge + \(tournament.rewardXP) bonus XP. Ties are decided by total answer time.",
                         icon: "crown")

                VStack(spacing: MASpacing.sm) {
                    if tournament.isRegistered { checkInOrJoin }
                    NavigationLink(value: TournamentRoute.bracket(tournament)) {
                        ButtonLabel(title: "View full bracket", icon: "square.grid.3x3", style: .secondary)
                    }
                    .buttonStyle(.plain)
                    if tournament.canWithdraw {
                        TextLink("Withdraw from tournament") { showWithdraw = true }
                            .frame(maxWidth: .infinity, minHeight: MASize.hitTarget)
                    }
                }
            }
        }
        .task { await model.loadProgress() }
        .refreshable { await model.loadProgress() }
        .sheet(isPresented: $showWithdraw) {
            WithdrawSheet(tournament: tournament) {
                Task {
                    await model.withdraw()
                    dismiss()
                }
            }
        }
        .alert("Couldn't check in", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    // Players check in first, then they can join their match.
    @ViewBuilder private var checkInOrJoin: some View {
        if model.tournament.isCheckedIn {
            Label("You're checked in", systemImage: "checkmark.circle.fill")
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(Color.ma.textCorrect)
                .frame(maxWidth: .infinity)
            NavigationLink(value: TournamentRoute.matchLobby(model.tournament)) {
                ButtonLabel(title: "Join next match lobby", icon: "play.fill")
            }
            .buttonStyle(.plain)
        } else if model.tournament.isCheckInOpen {
            PrimaryButton(model.isWorking ? "Checking in…" : "Check in", icon: "checkmark.circle",
                          isEnabled: !model.isWorking) {
                Task { await model.checkIn() }
            }
        } else if model.tournament.status != .completed && model.tournament.status != .cancelled {
            InfoNote(text: "Check-in opens 1 hour before the start, or when the host starts the tournament. Pull to refresh.",
                     icon: "clock")
        }
    }
}

// One round on the path: complete, up next, or locked. Each state has its own icon and label.
private struct RoundStepRow: View {
    let step: TournamentRoundStep

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.name)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(step.stage == .locked ? Color.ma.textMuted : Color.ma.textPrimary)
                Text(step.detail)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
            Text(label)
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(tint)
        }
        .padding(MASpacing.md)
        .background(step.stage == .upNext ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(step.stage == .upNext ? Color.ma.primary : Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private var icon: String {
        switch step.stage {
        case .complete: "checkmark.circle.fill"
        case .upNext: "play.circle.fill"
        case .locked: "lock.fill"
        }
    }

    private var label: String {
        switch step.stage {
        case .complete: "Complete"
        case .upNext: "Up next"
        case .locked: "Locked"
        }
    }

    private var tint: Color {
        switch step.stage {
        case .complete: Color.ma.correct
        case .upNext: Color.ma.primary
        case .locked: Color.ma.textMuted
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
                InfoNote(text: "You can withdraw before check-in. Once a round starts, leaving counts as a no-show loss.",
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
