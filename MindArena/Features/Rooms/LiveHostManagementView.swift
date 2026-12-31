//
//  LiveHostManagementView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Runs the host's side of a live match. The host's phone decides when the
// next question starts and writes it to the room, and every player follows.
@MainActor
@Observable
final class LiveHostViewModel {
    private(set) var room: GameRoom
    private(set) var questions: [LiveQuestion] = []
    // The quiz couldn't be loaded, so it's trying again.
    private(set) var questionsFailed = false
    private(set) var timeLeft: Int
    private(set) var isFinished = false
    var playerToRemove: RoomPlayer?
    var showEndConfirmation = false

    // How long the right answer shows in rooms saved before the host could choose.
    static let revealSeconds = 3

    private let service: RoomServiceProtocol
    private var listener: RoomListener?
    // Stops two "next question" calls happening at once.
    private var isMovingOn = false
    // Who is still connected, from Realtime Database (Abdullah's presence).
    private let presence: RoomPresenceWatcher
    // The host's own connection. If it drops, the game waits up to 45 s.
    private let hostPresence: PresenceService
    private(set) var isOffline = false
    private(set) var offlineSecondsLeft = TimedQuestionViewModel.reserveSeconds
    // Players already written as left, so it's only sent once.
    private var markedLeft: Set<String> = []
    // "Sara lost connection" and the like, for a host who only watches.
    private var notices = ConnectionNotices()
    private var currentNotice: ConnectionNotices.Notice?
    // Offline we can't tell who else is connected, so nothing is shown.
    var connectionNotice: ConnectionNotices.Notice? { isOffline || isFinished ? nil : currentNotice }
    // Answers of demo players that were already sent.
    private var demoSent: Set<String> = []

    init(room: GameRoom, service: RoomServiceProtocol? = nil) {
        self.room = room
        self.timeLeft = room.timerSeconds
        self.service = service ?? FirestoreRoomService()
        self.presence = RoomPresenceWatcher(roomId: room.id)
        self.hostPresence = PresenceService(roomId: room.id, uid: room.hostId)
    }

    isolated deinit {
        listener?.stop()
        presence.stop()
        hostPresence.stop()
    }

    var isPaused: Bool { room.status == .paused }

    var answeredCount: Int { activePlayers.filter(\.hasAnswered).count }

    // Players who left (45 s ran out) or were removed aren't waited for.
    var activePlayers: [RoomPlayer] {
        room.players.filter { $0.connection != .removed && $0.connection != .left }
    }

    // Players still in the game, then ones who left or were removed (they keep their points).
    var allPlayers: [RoomPlayer] {
        activePlayers + room.players.filter { $0.connection == .left }
            + room.players.filter { $0.connection == .removed } + room.removedPlayers.map { player in
            var player = player
            player.connection = .removed
            return player
        }
    }

    var totalQuestions: Int { questions.isEmpty ? room.questionCount : questions.count }

    var currentQuestion: LiveQuestion? {
        questions.indices.contains(room.questionIndex) ? questions[room.questionIndex] : nil
    }

    // Loads the questions, listens to the room, then runs the timer.
    func start() async {
        questions = await service.questions(for: room)
        if service.syncsLive && listener == nil {
            listener = service.listen(to: room) { [weak self] updated in
                self?.apply(updated)
            }
            presence.start()
            await startHostPresence()
        }
        // The game waits until the real questions are here.
        while questions.isEmpty && !isFinished && !Task.isCancelled {
            questionsFailed = true
            try? await Task.sleep(for: .seconds(3))
            questions = await service.questions(for: room)
        }
        questionsFailed = false
        await run()
    }

    // MARK: The host's own connection

    private func startHostPresence() async {
        guard !room.hostId.isEmpty else { return }
        hostPresence.onReturn = { [weak self] droppedAt in
            await self?.cameBack(droppedAt: droppedAt)
        }
        hostPresence.sendsBeat = true
        hostPresence.start()
        // If the app was closed mid-game the timer has to be moved on before it runs again.
        for _ in 0..<20 where !hostPresence.isReady {
            try? await Task.sleep(for: .milliseconds(250))
        }
    }

    // Back within 45 s: the game carries on. Later than that, it has already ended for the players.
    private func cameBack(droppedAt: Date?) async {
        guard let droppedAt, !isFinished else { return }
        if ServerClock.now.timeIntervalSince(droppedAt) > Double(TimedQuestionViewModel.reserveSeconds) {
            endGame()
        } else {
            await service.hostReturned(droppedAt: droppedAt, to: room)
        }
    }

    private func checkOwnConnection() {
        isOffline = !hostPresence.isOnline
        guard isOffline, let lostAt = hostPresence.lostAt else { return }
        let away = Int(ServerClock.now.timeIntervalSince(lostAt))
        offlineSecondsLeft = max(TimedQuestionViewModel.reserveSeconds - away, 0)
    }

    // In a tournament the opponent goes through if a player doesn't come back.
    private var isForfeit: Bool {
        !room.tournamentId.isEmpty && !room.players.isEmpty && activePlayers.count < 2
    }

    // Shows who dropped. After 45 s away a player is marked as left and keeps their points.
    private func checkConnections() {
        for index in room.players.indices {
            let player = room.players[index]
            guard player.connection != .removed, player.connection != .left else { continue }
            switch presence.connection(of: player.id) {
            case .left:
                room.players[index].connection = .left
                if !markedLeft.contains(player.id) {
                    markedLeft.insert(player.id)
                    let room = room
                    Task { await service.markLeft(playerID: player.id, in: room) }
                }
            case .disconnected:
                room.players[index].connection = .disconnected
            default:
                room.players[index].connection = .connected
            }
        }
    }

    private func checkNotices() {
        let next = notices.update(entries: presence.entries, players: room.players, removedIDs: room.removedIDs,
                                  hostId: room.hostId, myId: room.hostId,
                                  isEnded: isFinished || room.status == .ended, now: ServerClock.now).first
        if next != currentNotice { currentNotice = next }
    }

    // Ticks once a second until the match ends.
    private func run() async {
        var tick = 0
        while !isFinished && !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            if service.syncsLive {
                checkOwnConnection()
                // Offline we can't tell who else is connected, so nothing moves.
                if isOffline { continue }
                checkConnections()
                checkNotices()
                if isForfeit {
                    for id in markedLeft { await service.markLeft(playerID: id, in: room) }
                    endGame()
                    return
                }
            }
            guard !isPaused, !isMovingOn else { continue }
            if service.syncsLive {
                timeLeft = room.timeLeft()
                answerForDemoPlayers()
            } else {
                tick += 1
                timeLeft = max(timeLeft - 1, 0)
                answerForSamplePlayers(tick: tick)
            }
            let everyoneAnswered = !activePlayers.isEmpty && answeredCount == activePlayers.count
            // Without a timer it waits for everyone, or for the host to skip.
            if (room.hasTimer && timeLeft == 0) || everyoneAnswered {
                isMovingOn = true
                // The host chose this for the room (3 s in older rooms).
                try? await Task.sleep(for: .seconds(room.resultSeconds))
                if !isPaused && !isFinished && hostPresence.isOnline { await nextQuestion() }
                isMovingOn = false
            }
        }
    }

    func togglePause() {
        if isPaused {
            // Push the start time on by the time spent paused.
            if let started = room.questionStartedAt, let paused = room.pausedAt {
                room.questionStartedAt = ServerClock.now.addingTimeInterval(-paused.timeIntervalSince(started))
            }
            room.status = .live
            room.pausedAt = nil
            Task { await service.resume(room) }
        } else {
            room.status = .paused
            room.pausedAt = ServerClock.now
            Task { await service.pause(room) }
        }
    }

    func skipQuestion() {
        guard !isMovingOn else { return }
        Task { await nextQuestion() }
    }

    func remove(_ player: RoomPlayer) {
        guard let index = room.players.firstIndex(where: { $0.id == player.id }) else { return }
        let removed = room.players.remove(at: index)
        room.removedPlayers.append(removed)
        room.removedIDs.insert(removed.id)
        Task { await service.remove(playerID: player.id, from: room) }
    }

    func endGame() {
        room.status = .ended
        isFinished = true
        hostPresence.stop()
        Task { await service.close(room) }
    }

    private func nextQuestion() async {
        let next = room.questionIndex + 1
        guard next < totalQuestions else {
            endGame()
            return
        }
        // Updated here straight away, the listener confirms it a moment later.
        room.currentQuestion = next + 1
        room.questionStartedAt = ServerClock.now
        room.status = .live
        timeLeft = room.timerSeconds
        for index in room.players.indices {
            room.players[index].hasAnswered = false
        }
        await service.showQuestion(next, in: room)
    }

    private func apply(_ updated: GameRoom) {
        room = updated
        // Firestore doesn't know who is offline, so put that back straight away.
        checkConnections()
        if updated.status == .ended {
            isFinished = true
            hostPresence.stop()
        }
    }

    // Demo players answer after their own delay, once per question.
    private func answerForDemoPlayers() {
        guard let question = currentQuestion, let started = room.questionStartedAt,
              let firestore = service as? FirestoreRoomService else { return }
        let index = room.questionIndex
        let elapsed = ServerClock.now.timeIntervalSince(started)
        for player in activePlayers where DemoPlayers.isDemo(player.id) && player.answeredIndex != index {
            let key = "\(player.id)_\(index)"
            guard !demoSent.contains(key) else { continue }
            let plan = DemoPlayers.answer(player: player.id, game: room.id, index: index,
                                          difficulty: question.difficulty, timerSeconds: room.timerSeconds,
                                          facesRealPlayer: true, settings: DemoDirector.shared.settings)
            guard elapsed >= plan.seconds else { continue }
            demoSent.insert(key)
            let points = ScoringEngine.points(difficulty: question.difficulty, isCorrect: plan.isCorrect,
                                              secondsTaken: plan.seconds)
            let room = room
            Task {
                await firestore.answerAsDemo(playerID: player.id, questionIndex: index, points: points,
                                             isCorrect: plan.isCorrect, in: room)
            }
        }
    }

    // Sample data only: pretend players answer every few seconds.
    private func answerForSamplePlayers(tick: Int) {
        guard tick % 3 == 0,
              let index = room.players.firstIndex(where: { !$0.hasAnswered && $0.connection == .connected }) else { return }
        room.players[index].hasAnswered = true
        room.players[index].score += Difficulty.medium.basePoints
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
        Group {
            if model.room.hostPlays {
                HostPlayView(model: model)
            } else {
                monitor
            }
        }
        .navigationBarBackButtonHidden()
        .hidesTabBar()
        .task { await model.start() }
        .onChange(of: model.isFinished) { _, finished in
            if finished { router.replaceTop(with: .results(model.room)) }
        }
    }

    private var monitor: some View {
        @Bindable var model = model
        return RoomScreen(navigationTitle: model.room.name, isWide: true) {
            ScreenHeader(contextLabel: model.isPaused ? "Paused" : "Live", title: model.room.name)

            if model.isOffline {
                InfoNote(text: "You're offline. Come back in \(model.offlineSecondsLeft) seconds or the game ends.",
                         icon: "wifi.slash", tint: Color.ma.textWarning)
            }

            AdaptiveStack {
                MetricTile(value: "\(model.room.currentQuestion)/\(model.totalQuestions)", label: "Question", icon: "number")
                MetricTile(value: model.room.hasTimer ? "\(model.timeLeft)s" : "–",
                           label: model.room.hasTimer ? "Time left" : "No timer", icon: "clock")
                MetricTile(value: "\(model.answeredCount)/\(model.activePlayers.count)", label: "Answered", icon: "checkmark")
            }

            SideBySide {
                if model.isPaused {
                    pausedCard
                } else {
                    questionCard
                }

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Controls")
                    AdaptiveStack(spacing: MASpacing.sm) {
                        SecondaryButton(model.isPaused ? "Resume" : "Pause",
                                        icon: model.isPaused ? "play.fill" : "pause.fill") {
                            model.togglePause()
                        }
                        SecondaryButton("Skip", icon: "forward.end") {
                            model.skipQuestion()
                        }
                    }
                }
            } trailing: {
                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Players", actionTitle: "Invite") {
                        showShare = true
                    }
                    VStack(spacing: MASpacing.sm) {
                        ForEach(model.allPlayers) { player in
                            LivePlayerRow(player: player) {
                                model.playerToRemove = player
                            }
                        }
                    }
                }

                Button(role: .destructive) {
                    model.showEndConfirmation = true
                } label: {
                    ButtonLabel(title: "End game", icon: "stop.fill", style: .destructive)
                }
                .buttonStyle(.pressable)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            ConnectionBanner(notice: model.connectionNotice)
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
                Text(model.room.categoryName)
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
                if let question = model.currentQuestion {
                    Text(question.text)
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    Label("Correct answer: \(question.correctLetter) · \(question.options[question.correctIndex])",
                          systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textCorrect)
                    Text("Only you see this.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                } else {
                    LoadingView(text: model.questionsFailed ? "Couldn't load. Trying again…" : "Loading…")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                Text("Paused")
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("Answers are saved.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text("Question \(model.room.currentQuestion) of \(model.totalQuestions) · \(model.answeredCount) of \(model.activePlayers.count) answered")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                AdaptiveStack(spacing: MASpacing.sm) {
                    PrimaryButton("Resume", icon: "play.fill") { model.togglePause() }
                    SecondaryButton("End game") { model.showEndConfirmation = true }
                }
            }
        }
    }
}

// A player row in the live game: connection, answer state and a Remove button.
private struct LivePlayerRow: View {
    let player: RoomPlayer
    let onRemove: () -> Void

    // Removed or left players are greyed out and can't be removed again.
    private var isRemoved: Bool { player.connection == .removed || player.connection == .left }

    var body: some View {
        AdaptiveStack {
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
                    .foregroundStyle(player.hasAnswered ? Color.ma.textCorrect : Color.ma.textMuted)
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
        .cardSurface(Color.ma.bgSurface, radius: MARadius.md)
    }

    private var statusText: String {
        switch player.connection {
        case .removed: return "Removed · \(player.score.formatted()) points"
        case .left: return "Left · \(player.score.formatted()) points"
        case .disconnected: return "Reconnecting… seat saved for 45s"
        case .connected: return player.hasAnswered ? "Answered" : "Answering"
        }
    }
}

// Confirmation before ending the match for everyone.
struct EndGameSheet: View {
    let playerCount: Int
    let onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "End game") {
                ScreenHeader(title: "End the game?",
                             subtitle: "For all \(playerCount) players")
                InfoNote(text: "You can't undo this. Points so far count.",
                         icon: "exclamationmark.triangle", tint: Color.ma.textWarning)
                VStack(spacing: MASpacing.sm) {
                    Button(role: .destructive) {
                        dismiss()
                        onConfirm()
                    } label: {
                        ButtonLabel(title: "End game", icon: "stop.fill", style: .destructive)
                    }
                    .buttonStyle(.pressable)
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
    @Environment(SessionStore.self) private var session: SessionStore?
    // The host's own result, when they played.
    @State private var mine: MatchResultsViewModel
    @State private var showReview = false

    init(room: GameRoom) {
        self.room = room
        _mine = State(initialValue: MatchResultsViewModel(room: room))
    }

    // Removed players keep their points.
    private var standings: [MatchStanding] {
        MatchStanding.ranked(room.players + room.removedPlayers, myID: room.hostPlays ? room.hostId : nil)
    }

    private var isDraw: Bool { standings.filter { $0.place == 1 }.count > 1 }
    private var outcome: MatchOutcome {
        if room.hostPlays { return MatchOutcome(standings) }
        return isDraw ? .draw : .won
    }

    var body: some View {
        RoomScreen(navigationTitle: "Results", isWide: true) {
            ResultsHeader(title: isDraw ? "It's a draw!" : "Game over", subtitle: "\(room.quizTitle) · \(room.players.count) players", standings: standings,
                          myColor: session?.currentUser?.avatarTint ?? Color.ma.primary)

            LevelUpCard()

            if let result = mine.result {
                if let badge = result.newBadge { NewBadgeCard(unlock: badge) }

                AdaptiveStack {
                    MetricTile(count: result.points, label: "Points", icon: "star")
                    MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct", icon: "checkmark")
                    MetricTile(count: result.xpEarned, sign: "+", label: "XP", icon: "bolt")
                }
                if let note = result.xpNote { InfoNote(text: note, icon: "bolt") }
            }

            SideBySide {
                if standings.isEmpty {
                    EmptyStateView(icon: "person.2", title: "No players")
                }
                OtherPlaces(standings: standings)
                InfoNote(text: "Scores and XP are saved.", icon: "checkmark.seal")
            } trailing: {
                VStack(spacing: MASpacing.sm) {
                    if router.isFriendRoom {
                        PrimaryButton("Done", icon: "checkmark") { router.popToRoot() }
                    } else {
                        PrimaryButton("New game", icon: "plus") {
                            router.popToRoot()
                            router.push(.createRoom)
                        }
                    }
                    if room.hostPlays {
                        SecondaryButton("Review answers", icon: "list.bullet.clipboard") { showReview = true }
                    }
                    if !router.isFriendRoom {
                        SecondaryButton("Back", icon: "chevron.left") {
                            router.popToRoot()
                        }
                    }
                }
            }
        }
        .navigationBarBackButtonHidden()
        // A host who only watched celebrates the winner.
        .overlay {
            if !standings.isEmpty { ResultEffect(outcome: outcome) }
        }
        .navigationDestination(isPresented: $showReview) { AnswerReviewView(model: mine) }
        .task {
            guard room.hostPlays, mine.result == nil else { return }
            session?.addXP(await mine.load())
            SoundPlayer.shared.play(.finished)
        }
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
