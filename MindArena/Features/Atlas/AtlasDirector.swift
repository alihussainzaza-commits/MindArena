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
    // When nobody touches the screen
    case knock, nap, juggle, search, dance
    // When he is tapped
    case giggle, spin, hide, antennaPop, funnyFace, backflip, okayOkay
    // Moments in the rest of the app
    case celebrate, win, loss, nothingFound, offline, online, listen

    static let idleMoves: [AtlasAct] = [.knock, .nap, .juggle, .search, .dance]
    static let tapReactions: [AtlasAct] = [.giggle, .spin, .hide, .antennaPop, .funnyFace, .backflip]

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
        case .online: "We're back!"
        default: nil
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

    static let idleLimit = 3
    // Taps closer together than this are fast taps.
    static let fastTap: TimeInterval = 0.6
    let idleSeconds: TimeInterval

    // Not needed by the view, so changes here never redraw it.
    @ObservationIgnored private var quietSince = Date.now
    @ObservationIgnored private var idleCount = 0
    @ObservationIgnored private var hasSaidHello = false
    @ObservationIgnored private var lastIdle: AtlasAct?
    @ObservationIgnored private var lastReaction: AtlasAct?
    @ObservationIgnored private var fastTaps = 0
    @ObservationIgnored private var lastTap = Date.distantPast
    @ObservationIgnored private let random: (Int) -> Int

    init(idleSeconds: TimeInterval? = nil, random: @escaping (Int) -> Int = { Int.random(in: 0..<$0) }) {
        self.idleSeconds = idleSeconds ?? Self.defaultIdleSeconds
        self.random = random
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
        restart(at: now)
        isAsleep = false
        play(hasSaidHello ? .happyLook : .hello(name))
        hasSaidHello = true
    }

    func disappeared() {
        act = nil
    }

    // Any touch or scroll starts the 30 seconds again, and wakes him up.
    func touched(at now: Date = .now) {
        restart(at: now)
        guard isAsleep else { return }
        isAsleep = false
        play(.wakeUp)
    }

    func tapped(at now: Date = .now) {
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
        guard act == nil, !isAsleep, now.timeIntervalSince(quietSince) >= idleSeconds else { return }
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

    private var isReacting: Bool {
        guard let act else { return false }
        return act == .okayOkay || AtlasAct.tapReactions.contains(act)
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
