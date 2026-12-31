//
//  TimedQuestionViewModel.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

// Runs one player's side of a timed match: the countdown, answer locking,
// scoring, and the 45-second reconnect window.
@MainActor
@Observable
final class TimedQuestionViewModel {
    let room: GameRoom
    private(set) var questions: [LiveQuestion] = []
    // The quiz couldn't be loaded, so it's trying again.
    private(set) var questionsFailed = false
    private(set) var index = 0
    private(set) var timeLeft: Int
    private(set) var phase: AnswerPhase = .choosing
    var selected: Int?
    private(set) var score = 0
    private(set) var correctCount = 0
    private(set) var othersAnswered = 0
    private(set) var isFinished = false
    // True when the server refused the answer because time had run out.
    private(set) var answerWasLate = false

    // Connection
    private(set) var connection: ConnectionPhase = .online
    private(set) var reserveSecondsLeft = TimedQuestionViewModel.reserveSeconds
    private(set) var isReconnecting = false
    // A long outage never comes back, so the 45-second seat runs out.
    private var isLongOutage = false
    // When the connection dropped. The seat countdown is worked out from this.
    private var lostAt: Date?
    // Real connection tracking in a live room (sample matches simulate it instead).
    private var presence: PresenceService?
    // Answers saved before the app was closed, by question number.
    private var savedAnswers: [Int: RoomAnswer] = [:]
    // The last tick. A big gap means the app was in the background.
    private var lastTick: Date?
    private var hasLeft = false

    static let reserveSeconds = 45

    private let service: LiveGameServiceProtocol
    // Set in a live room, where the host moves everyone through the questions.
    let link: RoomMatchLink?

    // Rooms without a timer still use 20 seconds for quiz questions.
    let timerSeconds: Int

    init(room: GameRoom, service: LiveGameServiceProtocol? = nil, link: RoomMatchLink? = nil) {
        self.room = room
        self.timerSeconds = room.timerSeconds > 0 ? room.timerSeconds : 20
        self.timeLeft = timerSeconds
        self.service = service ?? MockLiveGameService()
        self.link = link
    }

    var isHostDriven: Bool { link?.isLive == true }
    var isPaused: Bool { link?.isPaused == true }
    var isHostAway: Bool { link?.isHostAway == true }
    var isHostGone: Bool { link?.isHostGone == true }
    // No answers while the host has paused or lost connection.
    var isFrozen: Bool { isPaused || isHostAway }

    var question: LiveQuestion? { questions.indices.contains(index) ? questions[index] : nil }
    var isLastQuestion: Bool { index >= questions.count - 1 }
    // False only in live rooms where the host chose no timer.
    var hasTimer: Bool { !isHostDriven || room.hasTimer }
    // Everyone in the room including this player. Tournament rounds have no roster, so use the limit.
    // Players who left or were removed don't count.
    var totalPlayers: Int {
        let players = (link?.room.players ?? room.players).filter { $0.connection != .left && $0.connection != .removed }
        return players.isEmpty ? max(room.maxPlayers, 2) : max(players.count, 2)
    }
    var otherPlayers: Int { totalPlayers - 1 }

    var answeredCount: Int {
        othersAnswered + (phase == .choosing ? 0 : 1)
    }

    // Live room: others can still answer, so the result time hasn't started yet.
    var isQuestionOpen: Bool {
        guard let link, isHostDriven else { return false }
        return !link.isTimeUp && answeredCount < totalPlayers
    }

    var progress: Double {
        guard !questions.isEmpty else { return 0 }
        return Double(index) / Double(questions.count)
    }

    func load() async {
        guard questions.isEmpty else { return }
        if let link, isHostDriven {
            link.start()
            // Tell the room we're here, and notice straight away if we drop.
            if !link.isHost {
                let presence = PresenceService(roomId: room.id, uid: link.playerID)
                presence.sendsBeat = true
                presence.start()
                self.presence = presence
            }
            questions = await link.questions()
            while questions.isEmpty && !isFinished && !hasLeft && !Task.isCancelled {
                questionsFailed = true
                try? await Task.sleep(for: .seconds(3))
                questions = await link.questions()
            }
            questionsFailed = false
            QuestionPoolService.markSeen(questions)
            await restoreAnswers()
        } else {
            questions = await service.questions(for: room)
        }
    }

    // Coming back after the app was closed: the score and answers are already saved in the room.
    private func restoreAnswers() async {
        guard let answers = await link?.savedAnswers(), !answers.isEmpty, phase == .choosing, score == 0 else { return }
        savedAnswers = Dictionary(answers.map { ($0.questionIndex, $0) }) { first, _ in first }
        score = answers.reduce(0) { $0 + $1.points }
        correctCount = answers.filter(\.isCorrect).count
        phase = startingPhase
    }

    // A question that was already answered opens locked.
    private var startingPhase: AnswerPhase {
        guard let saved = savedAnswers[index] else { return .choosing }
        return .locked(choice: saved.choice, points: saved.points)
    }

    // Ticks once a second. The live game keeps going even while the player is offline.
    // In a live room it checks 4 times a second, so the number flips at the same
    // moment as on the other phones (the time itself comes from the server clock).
    func run() async {
        while !isFinished && !Task.isCancelled {
            try? await Task.sleep(for: isHostDriven ? .milliseconds(250) : .seconds(1))
            if isHostDriven {
                checkBackgroundTime()
                followHost()
                watchConnection()
            } else if phase == .choosing {
                timeLeft = max(timeLeft - 1, 0)
                if timeLeft % 4 == 0, othersAnswered < otherPlayers {
                    othersAnswered += 1
                }
                if timeLeft == 0 {
                    phase = .timedOut
                    selected = nil
                }
            }
            if case .reconnecting(let attempt) = connection, let lostAt {
                let before = reserveSecondsLeft
                reserveSecondsLeft = max(Self.reserveSeconds - Int(Date.now.timeIntervalSince(lostAt)), 0)
                if reserveSecondsLeft <= 0 {
                    expire()
                } else if reserveSecondsLeft != before && reserveSecondsLeft % 10 == 0 && !isReconnecting {
                    // Try again automatically every 10 seconds.
                    // Not awaited, so the countdown keeps moving.
                    Task { await tryReconnect(attempt: attempt + 1) }
                }
            }
        }
    }

    // Live room: jump to the host's question, use the room's timer and stop when the host ends.
    private func followHost() {
        guard let link else { return }
        link.checkHost()
        link.checkPlayers()
        // The timer stays where it was until the host is back.
        if link.isHostAway { return }
        if link.questionIndex != index, questions.indices.contains(link.questionIndex) {
            index = link.questionIndex
            phase = startingPhase
            selected = nil
            answerWasLate = false
        }
        timeLeft = link.timeLeft
        othersAnswered = link.othersAnswered
        if phase == .choosing && (link.isTimeUp || link.isEnded) {
            phase = .timedOut
            selected = nil
        }
        if link.isEnded { isFinished = true }
    }

    func select(_ choice: Int) {
        guard phase == .choosing, !isFrozen else { return }
        selected = choice
    }

    // First tap picks an answer, a second tap on the same one sends it.
    // A different answer only moves the pick.
    func tap(_ choice: Int) {
        if selected == choice { submit() } else { select(choice) }
    }

    func submit() {
        guard phase == .choosing, !isFrozen, let choice = selected, let question else { return }
        // Once the timer hits 0 the answers are locked, even if the screen hasn't caught up yet.
        if isHostDriven, let link, link.isTimeUp {
            phase = .timedOut
            selected = nil
            return
        }
        let isCorrect = choice == question.correctIndex
        // Live rooms measure from the server's start time, so it's fair on every phone.
        let secondsTaken = isHostDriven ? (link?.secondsSinceStart ?? 0) : Double(timerSeconds - timeLeft)
        let points = ScoringEngine.points(difficulty: question.difficulty,
                                          isCorrect: isCorrect,
                                          secondsTaken: secondsTaken)
        score += points
        if isCorrect { correctCount += 1 }
        // Locked straight away, so the player can't change or send it twice.
        phase = .locked(choice: choice, points: points)
        guard let link else { return }
        let lockedIndex = index
        Task {
            let accepted = await link.submit(questionIndex: lockedIndex, choice: choice, isCorrect: isCorrect,
                                             points: points, secondsTaken: secondsTaken)
            guard !accepted else { return }
            // The server said it was too late, so take the points back.
            score -= points
            if isCorrect { correctCount -= 1 }
            if index == lockedIndex {
                answerWasLate = true
                phase = .timedOut
            }
        }
    }

    func nextQuestion() {
        guard !isLastQuestion else {
            isFinished = true
            return
        }
        index += 1
        timeLeft = timerSeconds
        phase = .choosing
        selected = nil
        othersAnswered = 0
    }

    // MARK: Connection

    // Sample matches only: lets every connection screen be shown without a real outage.
    func simulateConnectionDrop(long: Bool = false) {
        guard connection == .online || connection == .rejoined else { return }
        isLongOutage = long
        dropped(at: .now)
    }

    // Live room: follows the real connection from Realtime Database and the network monitor.
    private func watchConnection() {
        guard let presence else { return }
        // The host already gave the seat up, so there is nothing to come back to.
        if link?.isMarkedLeft == true && !isFinished && connection != .expired {
            expire()
            return
        }
        switch connection {
        // It can drop again while the "You're back in" screen is showing.
        case .online, .rejoined:
            if !presence.isOnline { dropped(at: .now) }
        case .reconnecting:
            // Came back by itself inside the 45 s.
            if presence.isOnline && !isReconnecting { connection = .rejoined }
        case .expired:
            break
        }
    }

    // iOS stops the app in the background, and the others see that as a drop. The 45 s
    // started when the app stopped, not when it was opened again.
    private func checkBackgroundTime() {
        let previous = lastTick
        lastTick = .now
        guard let previous, link?.isHost != true, Date.now.timeIntervalSince(previous) > 5,
              connection == .online || connection == .rejoined else { return }
        dropped(at: previous)
        // Asks Firebase for a fresh answer, the old connection may be gone.
        presence?.reconnectNow()
    }

    private func dropped(at time: Date) {
        lostAt = time
        reserveSecondsLeft = Self.reserveSeconds
        connection = .reconnecting(attempt: 1)
    }

    // The seat ran out. The player is marked as left and keeps their points.
    private func expire() {
        connection = .expired
        link?.markLeft()
        presence?.stop()
    }

    func tryReconnectNow() async {
        guard case .reconnecting(let attempt) = connection else { return }
        await tryReconnect(attempt: attempt + 1)
    }

    private func tryReconnect(attempt: Int) async {
        guard !isReconnecting else { return }
        isReconnecting = true
        let back: Bool
        if let presence {
            // Ask Firebase to reconnect now, then give it a moment.
            presence.reconnectNow()
            try? await Task.sleep(for: .seconds(2))
            back = presence.isOnline
        } else {
            back = await service.reconnect(to: room, attempt: attempt)
        }
        isReconnecting = false
        guard case .reconnecting = connection else { return }
        if back && !isLongOutage {
            connection = .rejoined
        } else {
            connection = .reconnecting(attempt: attempt)
        }
    }

    // Back to the current question. Anything missed while away already counts as 0.
    func continueAfterRejoin() {
        connection = .online
    }

    // Leaving on purpose. Mid-game this marks the player as left so nobody waits for them.
    // Also runs when the screen closes, which covers the "Leave game" button at the top.
    func leave() {
        guard !hasLeft else { return }
        hasLeft = true
        if isHostDriven && !isFinished && connection != .expired && link?.isHost != true {
            link?.markLeft()
        }
        presence?.stop()
    }
}
