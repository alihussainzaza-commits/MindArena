//
//  AtlasDirector.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// Everything Atlas can play.
enum AtlasAct: Hashable {
    // On Play home
    case hello(String), happyLook, asleep, wakeUp
    // Just flown in from the loading screen
    case arrival
    // When nobody touches the screen
    case knock, nap, juggle, search, dance
    // When he is tapped
    case giggle, spin, hide, antennaPop, funnyFace, backflip, okayOkay
    // When he was held and let go: put down, shaken up and down, or moved in a circle
    case landing, yoyo, whirl
    // Rubbed left and right, thrown up, or held still until he closed his eyes
    case tickled, thrown, putMeBack
    // The user was away from the app for a while
    case welcomeBack
    // Moments in the rest of the app
    case celebrate, nothingFound, offline, online, listen
    // The player won or lost against other people
    case win, winJump, winFlip, loss, cheerUp, hug
    // The player won or lost against Atlas himself
    case bow, faint, clap, littleDance, highFive, humble
    // Nobody won
    case shrug, fistBump, balance

    static let idleMoves: [AtlasAct] = [.knock, .nap, .juggle, .search, .dance]
    static let tapReactions: [AtlasAct] = [.giggle, .spin, .hide, .antennaPop, .funnyFace, .backflip]
    static let winReactions: [AtlasAct] = [.win, .winJump, .winFlip]
    static let lossReactions: [AtlasAct] = [.loss, .cheerUp, .hug]
    static let beatenReactions: [AtlasAct] = [.bow, .faint, .clap]
    static let botWinReactions: [AtlasAct] = [.littleDance, .highFive, .humble]
    static let drawReactions: [AtlasAct] = [.shrug, .fistBump, .balance]

    // Short words in his speech bubble, 5 at most.
    var bubble: String? {
        switch self {
        case .hello(let name): name.isEmpty ? "Hi!" : "Hi, \(name)!"
        case .knock: "Hello? Anyone?"
        case .search: "Where are you?"
        case .wakeUp: "I'm awake!"
        case .giggle: "Hehe!"
        case .hide: "Peekaboo!"
        case .antennaPop: "Got it!"
        case .okayOkay: "Okay, okay!"
        case .win: "You won!"
        case .loss: "So close!"
        case .shrug: "Nobody won!"
        case .yoyo: "Wheee!"
        case .whirl: "So dizzy!"
        case .tickled: "That tickles!"
        case .putMeBack: "Put me back?"
        case .welcomeBack: "You're back!"
        case .online: "We're back!"
        default: nil
        }
    }
}

// How a game ended, for Atlas's reaction and the animation on the page.
enum GameOutcome {
    case won, lost
    // Against Atlas.
    case beatAtlas, lostToAtlas
    // The same points, against anyone.
    case draw

    var isWin: Bool { self == .won || self == .beatAtlas }

    var reactions: [AtlasAct] {
        switch self {
        case .won: AtlasAct.winReactions
        case .lost: AtlasAct.lossReactions
        case .beatAtlas: AtlasAct.beatenReactions
        case .lostToAtlas: AtlasAct.botWinReactions
        case .draw: AtlasAct.drawReactions
        }
    }
}

// Decides what Atlas plays on Play home. He never does the same move twice in a row,
// and only one move plays at a time. There are no views here, so it can be tested.
@MainActor
@Observable
final class AtlasDirector {
    // What is playing now, nil when he just stands there.
    private(set) var act: AtlasAct?
    // Goes up with every new act, so the view knows when to start.
    private(set) var actID = 0
    private(set) var isAsleep = false
    // The loading screen is still in front. He's hidden and does nothing until arrived().
    private(set) var isBehindSplash: Bool

    // Where he stands on Play home, so the loading screen knows where to fly to.
    // nil while another screen is open.
    @ObservationIgnored var place: CGRect?
    static let idleLimit = 3
    // Taps closer together than this are fast taps.
    static let fastTap: TimeInterval = 0.6
    // Away from the app for this long, and he is happy to see the user again.
    static let awayLimit: TimeInterval = 30
    let idleSeconds: TimeInterval

    // Not needed by the view, so changes here never redraw it.
    @ObservationIgnored private var quietSince = Date.now
    @ObservationIgnored private var idleCount = 0
    @ObservationIgnored private var hasSaidHello = false
    @ObservationIgnored private var isOnPage = false
    @ObservationIgnored private var lastIdle: AtlasAct?
    @ObservationIgnored private var lastReaction: AtlasAct?
    @ObservationIgnored private var lastResults: [GameOutcome: AtlasAct] = [:]
    @ObservationIgnored private var isHeld = false
    @ObservationIgnored private var awaySince: Date?
    @ObservationIgnored private var fastTaps = 0
    @ObservationIgnored private var lastTap = Date.distantPast
    @ObservationIgnored private let random: (Int) -> Int

    init(idleSeconds: TimeInterval? = nil, startsBehindSplash: Bool = false, random: @escaping (Int) -> Int = { Int.random(in: 0..<$0) }) {
        self.idleSeconds = idleSeconds ?? Self.defaultIdleSeconds
        self.random = random
        isBehindSplash = startsBehindSplash
    }

    // 30 seconds. In debug builds it can be shorter with the launch argument: -atlasIdle 5
    private static var defaultIdleSeconds: TimeInterval {
        #if DEBUG
        let shorter = UserDefaults.standard.double(forKey: "atlasIdle")
        if shorter > 0 { return shorter }
        #endif
        return 30
    }

    // MARK: What happens on the page

    // Play home is on screen. The full hello is only once per launch.
    func appeared(name: String, at now: Date = .now) {
        isOnPage = true
        guard !isBehindSplash else { return }
        restart(at: now)
        isAsleep = false
        play(hasSaidHello ? .happyLook : .hello(name))
        hasSaidHello = true
    }

    // The loading screen is gone. On Play home a short wave is his hello for this launch,
    // and the 30 seconds start now.
    func arrived(at now: Date = .now) {
        guard isBehindSplash else { return }
        isBehindSplash = false
        restart(at: now)
        guard isOnPage else { return }
        hasSaidHello = true
        play(.arrival)
    }

    // The big hello after signing up, instead of the normal one.
    func welcomed(name: String, at now: Date = .now) {
        // Then the wave isn't needed any more.
        isBehindSplash = false
        restart(at: now)
        hasSaidHello = true
        play(.hello(name))
    }

    func disappeared() {
        act = nil
        isHeld = false
        isOnPage = false
        awaySince = nil
        place = nil
    }

    // A finger holds him. Whatever he was doing stops.
    func grabbed(at now: Date = .now) {
        guard !isBehindSplash else { return }
        restart(at: now)
        isAsleep = false
        isHeld = true
        play(nil)
    }

    // He is let go, and reacts to how he was moved.
    func released(after move: DragTracker.Move, at now: Date = .now) {
        restart(at: now)
        isHeld = false
        switch move {
        case .still: play(.landing)
        case .upAndDown: play(.yoyo)
        case .circle: play(.whirl)
        case .sideways: play(.tickled)
        case .thrown: play(.thrown)
        case .comfy: play(.putMeBack)
        }
    }

    // The drag was stopped by something else, like a call or the Home button.
    // He just goes back to his place.
    func dropped(at now: Date = .now) {
        guard isHeld else { return }
        restart(at: now)
        isHeld = false
        play(nil)
    }

    // The app went to the background while Play home was open.
    func leftApp(at now: Date = .now) {
        awaySince = now
    }

    // The app is open again. A hello or a reaction that is still busy goes first.
    func cameBack(at now: Date = .now) {
        guard let since = awaySince else { return }
        awaySince = nil
        guard isOnPage, !isBehindSplash, now.timeIntervalSince(since) >= Self.awayLimit else { return }
        restart(at: now)
        guard act == nil || isAsleep || isIdling else { return }
        isAsleep = false
        play(.welcomeBack)
    }

    // A different reaction than after the last game that ended like this.
    func reaction(to outcome: GameOutcome) -> AtlasAct {
        let next = pick(from: outcome.reactions, not: lastResults[outcome])
        lastResults[outcome] = next
        return next
    }

    // Any touch or scroll starts the 30 seconds again. It stops an idle move or wakes him up.
    func touched(at now: Date = .now) {
        guard !isBehindSplash else { return }
        restart(at: now)
        if isAsleep {
            isAsleep = false
            play(.wakeUp)
        } else if isIdling {
            play(nil)
        }
    }

    func tapped(at now: Date = .now) {
        guard !isBehindSplash else { return }
        let wasAsleep = isAsleep
        touched(at: now)
        fastTaps = now.timeIntervalSince(lastTap) <= Self.fastTap ? fastTaps + 1 : 1
        lastTap = now
        if fastTaps >= 5 {
            fastTaps = 0
            play(.okayOkay)
        } else if !wasAsleep && !isReacting {
            lastReaction = pick(from: AtlasAct.tapReactions, not: lastReaction)
            play(lastReaction)
        }
    }

    // Called every second. It only does something after 30 quiet seconds.
    func tick(at now: Date = .now) {
        guard act == nil, !isAsleep, !isHeld, !isBehindSplash, now.timeIntervalSince(quietSince) >= idleSeconds else { return }
        idleCount += 1
        lastIdle = pick(from: AtlasAct.idleMoves, not: lastIdle)
        play(lastIdle)
    }

    // The view tells when a move is over. After 3 idle moves without a touch he goes to sleep.
    func finished(_ id: Int, at now: Date = .now) {
        guard id == actID, act != nil else { return }
        act = nil
        quietSince = max(quietSince, now)
        if idleCount >= Self.idleLimit {
            isAsleep = true
            play(.asleep)
        }
    }

    // MARK: Helpers

    private var isIdling: Bool { act.map(AtlasAct.idleMoves.contains) ?? false }

    private var isReacting: Bool {
        guard let act else { return false }
        return [.wakeUp, .okayOkay, .landing, .yoyo, .whirl, .tickled, .thrown, .putMeBack].contains(act) || AtlasAct.tapReactions.contains(act)
    }

    private func restart(at now: Date) {
        quietSince = now
        idleCount = 0
    }

    private func play(_ next: AtlasAct?) {
        act = next
        actID += 1
    }

    private func pick(from acts: [AtlasAct], not last: AtlasAct?) -> AtlasAct {
        let choices = acts.filter { $0 != last }
        return choices[random(choices.count)]
    }
}
