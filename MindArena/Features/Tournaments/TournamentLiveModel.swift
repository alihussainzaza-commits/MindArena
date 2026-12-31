//
//  TournamentLiveModel.swift
//  MindArena
//
//  Created by Ali Hussain on 28/12/2026.
//

import SwiftUI

// Follows one tournament and plays the user's matches in it. Matches open and
// rounds start by themselves, the player only answers the questions.
@MainActor
@Observable
final class TournamentLiveModel {
    private(set) var snapshot: TournamentSnapshot
    private(set) var state = TournamentState(phase: .upcoming)
    private(set) var now = ServerClock.now
    private(set) var isLoaded = false
    private(set) var rewards = TournamentRewards()

    // The match being played.
    private(set) var play: TournamentPlay?
    private(set) var questions: [LiveQuestion] = []
    private(set) var index = 0
    private(set) var phase: AnswerPhase = .choosing
    private(set) var selected: Int?
    // True while a question or its answer is on screen.
    private(set) var isAnswering = false

    var errorMessage: String?
    // Adds new xp to the level card.
    var onXP: (Int) -> Void = { _ in }

    let uid: String?
    // The host and people who didn't register only watch.
    private let isPlayer: Bool
    private let service: TournamentServiceProtocol

    private var questionEndsAt = Date.distantFuture
    private var feedbackEndsAt = Date.distantFuture
    private var questionsRound = 0
    private var isLoadingQuestions = false
    private var isJoining = false
    private var savedResults = -1
    private var hasClosed = false

    init(tournament: Tournament, uid: String?, isPlayer: Bool = true, service: TournamentServiceProtocol? = nil) {
        snapshot = TournamentSnapshot(tournament: tournament)
        self.uid = uid
        self.isPlayer = isPlayer
        self.service = service ?? FirestoreTournamentService()
    }

    var tournament: Tournament { snapshot.tournament }
    var question: LiveQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var timeLeft: Int { max(0, Int(questionEndsAt.timeIntervalSince(now).rounded(.up))) }
    var isCancelled: Bool { tournament.status == .cancelled }
    var myMatch: BracketMatch? { isPlayer ? state.currentMatch(of: uid) : nil }

    // For the animation on the player's page.
    var isKnockedOut: Bool { state.isOut(uid) }
    var isChampion: Bool {
        guard let uid, state.phase == .finished else { return false }
        return state.matches.first { $0.round == state.totalRounds }?.winnerId == uid
    }

    // The last match this player finished, for the result message.
    var lastMatch: BracketMatch? {
        state.matches.last { $0.isDecided && !$0.isBye && ($0.playerAId == uid || $0.playerBId == uid) }
    }

    var opponentPlay: TournamentPlay? {
        play.flatMap { snapshot.play(of: $0.opponentId, round: $0.round) }
    }

    // My own answers show straight away, the others come from the server.
    func play(of playerID: String?, in round: Int) -> TournamentPlay? {
        if let play, play.uid == playerID, play.round == round { return play }
        return snapshot.play(of: playerID, round: round)
    }

    // MARK: Following the tournament

    func listen() async {
        for await latest in service.watch(tournament) {
            snapshot = latest
            isLoaded = true
            step()
            await scheduleReminder()
        }
    }

    // Twice a second, so the countdowns and the next round are on time.
    func tick() async {
        while !Task.isCancelled {
            if isLoaded { step() }
            try? await Task.sleep(for: .milliseconds(500))
        }
    }

    // Moves everything on to the current time.
    func step(at time: Date? = nil) {
        now = time ?? ServerClock.now
        guard !isCancelled else {
            stopAnswering()
            return
        }
        state = snapshot.state(at: now)
        closeIfOver()
        collectRewards()
        guard isPlayer else { return }

        guard let match = state.currentMatch(of: uid) else {
            // Decided early, e.g. the opponent left or never came.
            if !isShowingLastAnswer { stopAnswering() }
            prepareQuestions()
            return
        }
        if play?.round != match.round { enter(match) }
        loadQuestions(for: match.round)
        moveQuestion()
    }

    // Lets the player see the last answer even if it ended the match.
    private var isShowingLastAnswer: Bool {
        isAnswering && play?.finishedAt != nil && now < feedbackEndsAt
    }

    private func stopAnswering() {
        isAnswering = false
        phase = .choosing
        selected = nil
    }

    // MARK: Playing

    private func enter(_ match: BracketMatch) {
        guard let uid, !isJoining else { return }
        // Coming back after the app was closed.
        if let saved = snapshot.play(of: uid, round: match.round) {
            play = saved
            isAnswering = false
            return
        }
        guard now <= state.roundStart.addingTimeInterval(TournamentSchedule.joinWindow) else { return }
        let opponent = (match.playerAId == uid ? match.playerBId : match.playerAId) ?? ""
        let new = TournamentPlay(tournamentId: tournament.id, round: match.round, uid: uid, opponentId: opponent,
                                 questionCount: tournament.questionsPerRound, timerSeconds: tournament.timerSeconds,
                                 joinedAt: now)
        isJoining = true
        Task {
            // If it fails, the next step tries again.
            do {
                try await service.join(new)
                play = new
            } catch {}
            isJoining = false
        }
    }

    private func moveQuestion() {
        guard var current = play, current.leftAt == nil, !questions.isEmpty else { return }
        if !isAnswering {
            guard current.finishedAt == nil else { return }
            index = current.results.count
            guard index < questions.count else {
                current.finishedAt = now
                play = current
                save(current)
                return
            }
            startQuestion()
        } else if phase == .choosing, now >= questionEndsAt {
            // Also counts the questions that went by while the app was in the background.
            let each = Double(current.timerSeconds) + TournamentSchedule.feedback
            let missed = 1 + Int(now.timeIntervalSince(questionEndsAt) / each)
            for _ in 0..<min(missed, questions.count - index) { record(isCorrect: false, seconds: Double(current.timerSeconds)) }
            index = (play?.results.count ?? 1) - 1
            phase = .timedOut
            showAnswer()
        } else if phase != .choosing, now >= feedbackEndsAt {
            if current.finishedAt != nil {
                stopAnswering()
            } else {
                index = current.results.count
                startQuestion()
            }
        }
    }

    private func startQuestion() {
        isAnswering = true
        selected = nil
        phase = .choosing
        questionEndsAt = now.addingTimeInterval(Double(tournament.timerSeconds))
    }

    func select(_ choice: Int) {
        if phase == .choosing { selected = choice }
    }

    // First tap picks an answer, a second tap on the same one sends it.
    // A different answer only moves the pick.
    func tap(_ choice: Int) {
        if selected == choice { submit() } else { select(choice) }
    }

    func submit() {
        guard isAnswering, phase == .choosing, let selected, let question else { return }
        let left = questionEndsAt.timeIntervalSince(ServerClock.now)
        let taken = min(max(Double(tournament.timerSeconds) - left, 0.1), Double(tournament.timerSeconds) - 0.1)
        let isCorrect = selected == question.correctIndex
        let points = ScoringEngine.points(difficulty: question.difficulty, isCorrect: isCorrect, secondsTaken: taken)
        record(isCorrect: isCorrect, seconds: taken, points: points)
        phase = .locked(choice: selected, points: points)
        showAnswer()
    }

    // Saved after every question, so everyone watching sees it.
    private func record(isCorrect: Bool, seconds: Double, points: Int = 0) {
        guard var current = play else { return }
        current.results.append(isCorrect)
        current.seconds.append(seconds)
        current.points += points
        if current.results.count >= questions.count { current.finishedAt = now }
        play = current
        save(current)
    }

    private func showAnswer() {
        feedbackEndsAt = ServerClock.now.addingTimeInterval(TournamentSchedule.feedback)
    }

    private func save(_ play: TournamentPlay) {
        Task {
            do {
                try await service.save(play)
            } catch {
                errorMessage = "Your last answer couldn't be saved. Check your connection."
            }
        }
    }

    // Giving up lets the opponent through.
    func leaveMatch() {
        guard var current = play, current.finishedAt == nil else { return }
        current.leftAt = now
        play = current
        stopAnswering()
        save(current)
    }

    // MARK: Questions

    // Loaded during the countdown, so a round starts without waiting.
    private func prepareQuestions() {
        switch state.phase {
        case .rest(let next) where !state.isOut(uid): loadQuestions(for: next)
        case .upcoming where state.roundStart.timeIntervalSince(now) < 120: loadQuestions(for: 1)
        default: break
        }
    }

    private func loadQuestions(for round: Int) {
        guard questionsRound != round || questions.isEmpty, !isLoadingQuestions, !isAnswering else { return }
        isLoadingQuestions = true
        Task {
            questions = await service.questions(for: tournament, round: round)
            questionsRound = round
            QuestionPoolService.markSeen(questions)
            // Doesn't ask again straight away when it failed.
            if questions.isEmpty { try? await Task.sleep(for: .seconds(2)) }
            isLoadingQuestions = false
        }
    }

    // MARK: After a match

    private func collectRewards() {
        guard isPlayer else { return }
        let mine = state.matches.filter { $0.isDecided && ($0.playerAId == uid || $0.playerBId == uid) }.count
        let results = mine + (state.phase == .finished ? 100 : 0)
        guard mine > 0, results != savedResults else { return }
        savedResults = results
        let (snapshot, state) = (snapshot, state)
        Task {
            let collected = await service.collectRewards(snapshot, state: state)
            rewards.newXP += collected.newXP
            rewards.blockedRounds.formUnion(collected.blockedRounds)
            if collected.newXP > 0 { onXP(collected.newXP) }
        }
    }

    private func closeIfOver() {
        guard !hasClosed, tournament.hostId == uid, tournament.canEdit,
              state.phase == .finished || state.phase == .notEnoughPlayers else { return }
        hasClosed = true
        Task { await service.close(tournament, state: state) }
    }

    private func scheduleReminder() async {
        guard isPlayer else { return }
        if tournament.isRegistered && tournament.canEdit {
            await TournamentReminder.schedule(for: tournament)
        } else {
            TournamentReminder.cancel(for: tournament)
        }
    }
}

// "5 days", "2 h 5 min" or "1:09", for the countdowns.
enum Countdown {
    static func text(to date: Date, from now: Date) -> String {
        let seconds = max(0, Int(date.timeIntervalSince(now).rounded(.up)))
        switch seconds {
        case 172_800...: return "\(seconds / 86_400) days"
        case 3600...: return "\(seconds / 3600) h \(seconds % 3600 / 60) min"
        default: return "\(seconds / 60):" + String(format: "%02d", seconds % 60)
        }
    }
}
