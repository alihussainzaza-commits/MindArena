//
//  LiveHostManagementView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Runs the host's side of a live match: the timer, who has answered, and the
// pause / skip / remove / end controls.
@MainActor
@Observable
final class LiveHostViewModel {
    private(set) var room: GameRoom
    private(set) var timeLeft: Int
    private(set) var isPaused = false
    private(set) var isFinished = false
    var playerToRemove: RoomPlayer?
    var showEndConfirmation = false

    private let service: RoomServiceProtocol

    init(room: GameRoom, service: RoomServiceProtocol? = nil) {
        self.room = room
        self.timeLeft = room.timerSeconds
        self.service = service ?? FirestoreRoomService()
    }

    var answeredCount: Int { activePlayers.filter(\.hasAnswered).count }

    // Removed players stay in the standings but aren't playing anymore.
    var activePlayers: [RoomPlayer] { room.players.filter { $0.connection != .removed } }

    var currentQuestion: AnswerReviewItem {
        let questions = SeedData.sampleReview
        return questions[(room.currentQuestion - 1) % questions.count]
    }

    var correctLetter: String {
        ["A", "B", "C", "D"][currentQuestion.correctIndex]
    }

    // Ticks once a second until the match ends. Pausing freezes the timer.
    func run() async {
        var tick = 0
        while !isFinished && !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard !isPaused else { continue }
            tick += 1
            timeLeft = max(timeLeft - 1, 0)
            // Sample players answer every few seconds.
            if tick % 3 == 0, let index = room.players.firstIndex(where: { !$0.hasAnswered && $0.connection == .connected }) {
                room.players[index].hasAnswered = true
                room.players[index].score += Difficulty.medium.basePoints
            }
            if timeLeft == 0 || answeredCount == activePlayers.count {
                try? await Task.sleep(for: .seconds(1))
                nextQuestion()
            }
        }
    }

    func togglePause() {
        isPaused.toggle()
    }

    func skipQuestion() {
        nextQuestion()
    }

    func remove(_ player: RoomPlayer) {
        guard let index = room.players.firstIndex(where: { $0.id == player.id }) else { return }
        room.players[index].connection = .removed
        Task { await service.remove(playerID: player.id, from: room) }
    }

    func endGame() {
        room.status = .ended
        isFinished = true
        Task { await service.close(room) }
    }

    private func nextQuestion() {
        guard room.currentQuestion < room.questionCount else {
            endGame()
            return
        }
        room.currentQuestion += 1
        timeLeft = room.timerSeconds
        for index in room.players.indices {
            room.players[index].hasAnswered = false
        }
    }
}

struct LiveHostManagementView: View {
    @Environment(HostRouter.self) private var router
    @State private var model: LiveHostViewModel
    @State private var showShare = false

    init(room: GameRoom) {
        _model = State(initialValue: LiveHostViewModel(room: room))
    }

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: model.room.name) {
            ScreenHeader(contextLabel: "Challenge Host · \(model.isPaused ? "Paused" : "Live")",
                         title: model.room.name)

            HStack(spacing: MASpacing.md) {
                MetricTile(value: "\(model.room.currentQuestion)/\(model.room.questionCount)", label: "Question", icon: "number")
                MetricTile(value: "\(model.timeLeft)s", label: "Time left", icon: "clock")
                MetricTile(value: "\(model.answeredCount)/\(model.activePlayers.count)", label: "Answered", icon: "checkmark")
            }

            if model.isPaused {
                pausedCard
            } else {
                questionCard
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Live controls")
                HStack(spacing: MASpacing.sm) {
                    SecondaryButton(model.isPaused ? "Resume" : "Pause game",
                                    icon: model.isPaused ? "play.fill" : "pause.fill") {
                        model.togglePause()
                    }
                    SecondaryButton("Skip question", icon: "forward.end") {
                        model.skipQuestion()
                    }
                }
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Manage players", actionTitle: "Invite code") {
                    showShare = true
                }
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.room.players) { player in
                        LivePlayerRow(player: player) {
                            model.playerToRemove = player
                        }
                    }
                }
            }

            Button(role: .destructive) {
                model.showEndConfirmation = true
            } label: {
                Label("End game for everyone", systemImage: "stop.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: MASize.buttonLarge)
                    .foregroundStyle(Color.ma.textError)
                    .overlay(
                        RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                            .stroke(Color.ma.textError, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .navigationBarBackButtonHidden()
        .task { await model.run() }
        .onChange(of: model.isFinished) { _, finished in
            if finished { router.replaceTop(with: .results(model.room)) }
        }
        .sheet(isPresented: $showShare) {
            ShareRoomCodeView(room: model.room)
        }
        .sheet(item: $model.playerToRemove) { player in
            RemovePlayerSheet(player: player, isLive: true) { _ in
                model.remove(player)
            }
        }
        .sheet(isPresented: $model.showEndConfirmation) {
            EndGameSheet(playerCount: model.activePlayers.count) {
                model.endGame()
            }
        }
    }

    private var questionCard: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("Current question · \(model.room.categoryName)")
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
                Text(model.currentQuestion.question)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Label("Correct answer: \(model.correctLetter) · \(model.currentQuestion.options[model.currentQuestion.correctIndex])",
                      systemImage: "checkmark.circle.fill")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.correct)
                Text("Only you can see the correct answer.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }

    // Shown while the match is paused.
    private var pausedCard: some View {
        CardView(fill: Color.ma.bgSelected) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Label("Match paused", systemImage: "pause.circle.fill")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textWarning)
                Text("Players see: Waiting for host")
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("The timer is frozen. Submitted answers are preserved; unanswered questions remain locked until you resume.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text("Question \(model.room.currentQuestion) of \(model.room.questionCount) · \(model.answeredCount) of \(model.activePlayers.count) players answered")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                HStack(spacing: MASpacing.sm) {
                    PrimaryButton("Resume match", icon: "play.fill") { model.togglePause() }
                    SecondaryButton("End match early") { model.showEndConfirmation = true }
                }
            }
        }
    }
}

// A player row in the live game: connection, answer state and a Remove button.
private struct LivePlayerRow: View {
    let player: RoomPlayer
    let onRemove: () -> Void

    private var isRemoved: Bool { player.connection == .removed }

    var body: some View {
        HStack(spacing: MASpacing.md) {
            AvatarInitials(name: player.nickname, size: 36, tint: Color.ma.reasoning)
            VStack(alignment: .leading, spacing: 2) {
                Text(player.nickname)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(isRemoved ? Color.ma.textMuted : Color.ma.textPrimary)
                    .strikethrough(isRemoved)
                Text(statusText)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
            if !isRemoved {
                Image(systemName: player.hasAnswered ? "checkmark.circle.fill" : "ellipsis.circle")
                    .foregroundStyle(player.hasAnswered ? Color.ma.correct : Color.ma.textMuted)
                    .accessibilityHidden(true)
                Button("Remove", action: onRemove)
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textError)
                    .frame(minHeight: MASize.hitTarget)
                    .accessibilityLabel("Remove \(player.nickname)")
            }
        }
        .padding(.horizontal, MASpacing.md)
        .padding(.vertical, MASpacing.sm)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
    }

    private var statusText: String {
        if isRemoved { return "Removed · \(player.score.formatted()) pts kept" }
        return "Connected · \(player.hasAnswered ? "Answered" : "Answering")"
    }
}

// Confirmation before ending the match for everyone.
struct EndGameSheet: View {
    let playerCount: Int
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "End match") {
                ScreenHeader(contextLabel: "Challenge Host · Live game",
                             title: "End the match early?",
                             subtitle: "End for all \(playerCount) players")
                InfoNote(text: "The current question closes. Final standings use earned points only. This cannot be resumed.",
                         icon: "exclamationmark.triangle", tint: Color.ma.textWarning)
                VStack(spacing: MASpacing.sm) {
                    Button(role: .destructive) {
                        dismiss()
                        onConfirm()
                    } label: {
                        Label("Confirm and show standings", systemImage: "stop.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: MASize.buttonLarge)
                            .foregroundStyle(Color.ma.textOnPrimary)
                            .background(Color.ma.wrong)
                            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    SecondaryButton("Keep playing") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Host results

struct HostMatchResultsView: View {
    let room: GameRoom
    @Environment(HostRouter.self) private var router

    // Highest score first. Removed players keep their points.
    private var standings: [MatchStanding] {
        room.players
            .sorted { $0.score > $1.score }
            .enumerated()
            .map { MatchStanding(id: $1.id, place: $0 + 1, name: $1.nickname, points: $1.score) }
    }

    var body: some View {
        RoomScreen(navigationTitle: "Results") {
            ScreenHeader(contextLabel: "Challenge Host · \(room.name)",
                         title: "Match complete",
                         subtitle: "\(room.quizTitle) · \(room.players.count) players")

            VStack(alignment: .leading, spacing: MASpacing.md) {
                RoomSectionHeader(title: "Final standings")
                if standings.isEmpty {
                    EmptyStateView(icon: "person.2", title: "No players", message: "Nobody joined this match.")
                } else {
                    VStack(spacing: MASpacing.sm) {
                        ForEach(standings) { StandingRow(standing: $0) }
                    }
                }
            }

            InfoNote(text: "Scores are saved. Players receive match XP and eligible badges; early-ended matches award only earned points.",
                     icon: "checkmark.seal")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Create another room", icon: "plus") {
                    router.popToRoot()
                    router.push(.createRoom)
                }
                SecondaryButton("Back to hosting hub", icon: "chevron.left") {
                    router.popToRoot()
                }
            }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview("Live host · dark") {
    NavigationStack {
        LiveHostManagementView(room: SeedData.liveHostedRoom)
    }
    .environment(HostRouter())
    .preferredColorScheme(.dark)
}

#Preview("Host results · light") {
    NavigationStack {
        HostMatchResultsView(room: SeedData.liveHostedRoom)
    }
    .environment(HostRouter())
    .preferredColorScheme(.light)
}

#Preview("End game · dark") {
    EndGameSheet(playerCount: 4) {}
        .preferredColorScheme(.dark)
}
