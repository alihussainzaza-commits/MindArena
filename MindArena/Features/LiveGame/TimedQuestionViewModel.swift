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

    static let reserveSeconds = 45
    static let maxAttempts = 3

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

    var progress: Double {
        guard !questions.isEmpty else { return 0 }
        return Double(index) / Double(questions.count)
    }

    func load() async {
        guard questions.isEmpty else { return }
        if let link, isHostDriven {
            link.start()
            // Tell the room we're here, and notice straight away if we drop.
            let presence = PresenceService(roomId: room.id, uid: link.playerID)
            presence.start()
            self.presence = presence
            questions = await link.questions()
        } else {
            questions = await service.questions(for: room)
        }
    }

    // Ticks once a second. The live game keeps going even while the player is offline.
    // In a live room it checks 4 times a second, so the number flips at the same
    // moment as on the other phones (the time itself comes from the server clock).
    func run() async {
        while !isFinished && !Task.isCancelled {
            try? await Task.sleep(for: isHostDriven ? .milliseconds(250) : .seconds(1))
            if isHostDriven {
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
                    await tryReconnect(attempt: attempt + 1)
                }
            }
        }
    }

    // Live room: jump to the host's question, use the room's timer and stop when the host ends.
    private func followHost() {
        guard let link else { return }
        link.checkHost()
        // The timer stays where it was until the host is back.
        if link.isHostAway { return }
        if link.questionIndex != index, questions.indices.contains(link.questionIndex) {
            index = link.questionIndex
            phase = .choosing
            selected = nil
            answerWasLate = false
        }
        timeLeft = link.timeLeft
        othersAnswered = link.othersAnswered
        if phase == .choosing && (timeLeft == 0 || link.isEnded) {
            phase = .timedOut
            selected = nil
        }
        if link.isEnded { isFinished = true }
    }

    func select(_ choice: Int) {
        guard phase == .choosing, !isFrozen else { return }
        selected = choice
    }

    func submit() {
        guard phase == .choosing, !isFrozen, let choice = selected, let question else { return }
        // Once the timer hits 0 the answers are locked, even if the screen hasn't caught up yet.
        if isHostDriven, let link, link.timeLeft == 0 {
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
            let accepted = await link.submit(choice: choice, isCorrect: isCorrect,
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
        guard connection == .online else { return }
        isLongOutage = long
        dropped()
    }

    // Live room: follows the real connection from Realtime Database and the network monitor.
    private func watchConnection() {
        guard let presence else { return }
        switch connection {
        case .online:
            if !presence.isOnline { dropped() }
        case .reconnecting:
            // Came back by itself inside the 45 s.
            if presence.isOnline && !isReconnecting { connection = .rejoined }
        case .rejoined, .expired:
            break
        }
    }

    private func dropped() {
        lostAt = .now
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
            connection = .reconnecting(attempt: min(attempt, Self.maxAttempts))
        }
    }

    // Back to the current question. Anything missed while away already counts as 0.
    func continueAfterRejoin() {
        connection = .online
    }

    // Leaving on purpose. Mid-game this marks the player as left so nobody waits for them.
    func leave() {
        if isHostDriven && !isFinished && connection != .expired {
            link?.markLeft()
        }
        presence?.stop()
    }

    // The screen closed (for example the match summary opened), so stop sending presence.
    func stopPresence() {
        presence?.stop()
    }
}
