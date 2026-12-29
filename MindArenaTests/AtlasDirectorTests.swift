//
//  AtlasDirectorTests.swift
//  MindArenaTests
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import Foundation
import SwiftUI
import Testing
@testable import MindArena

@MainActor
struct AtlasDirectorTests {
    private let start = Date(timeIntervalSince1970: 1_000_000)
    private func at(_ seconds: Double) -> Date { start.addingTimeInterval(seconds) }

    // A director on Play home that has already said hello.
    private func ready(random: @escaping (Int) -> Int = { _ in 0 }) -> AtlasDirector {
        let director = AtlasDirector(idleSeconds: 30, random: random)
        director.appeared(name: "Alex", at: start)
        director.finished(director.actID, at: start)
        return director
    }

    @Test func fullHelloOnlyOncePerLaunch() {
        let director = AtlasDirector(idleSeconds: 30)
        director.appeared(name: "Alex", at: start)
        #expect(director.act == .hello("Alex"))
        director.disappeared()
        director.appeared(name: "Alex", at: at(10))
        #expect(director.act == .happyLook)
    }

    @Test func idleMoveAfterThirtySeconds() {
        let director = ready()
        director.tick(at: at(29))
        #expect(director.act == nil)
        director.tick(at: at(30))
        #expect(director.act.map(AtlasAct.idleMoves.contains) == true)
    }

    @Test func touchStartsTheThirtySecondsAgain() {
        let director = ready()
        director.touched(at: at(25))
        director.tick(at: at(40))
        #expect(director.act == nil)
        director.tick(at: at(55))
        #expect(director.act != nil)
    }

    // With the same random number every time, the move still has to change.
    @Test func neverTheSameMoveTwiceInARow() {
        let director = ready()
        var last: AtlasAct?
        for round in 1...20 {
            director.touched(at: at(Double(round) * 100))
            director.tick(at: at(Double(round) * 100 + 30))
            #expect(director.act != nil && director.act != last)
            last = director.act
            director.finished(director.actID, at: at(Double(round) * 100 + 35))
        }
        last = nil
        for tap in 1...20 {
            director.tapped(at: at(5000 + Double(tap) * 10))
            #expect(director.act.map(AtlasAct.tapReactions.contains) == true)
            #expect(director.act != last)
            last = director.act
            director.finished(director.actID, at: at(5005 + Double(tap) * 10))
        }
    }

    @Test func onlyOneMoveAtATime() {
        let director = ready()
        director.tick(at: at(30))
        let first = director.actID
        director.tick(at: at(90))
        #expect(director.actID == first)
        // An old move that ends late doesn't stop the new one.
        director.tapped(at: at(91))
        director.finished(first, at: at(92))
        #expect(director.act != nil)
    }

    @Test func fallsAsleepAfterThreeIdleMoves() {
        let director = ready()
        for round in 1...3 {
            #expect(!director.isAsleep)
            director.tick(at: at(Double(round) * 40))
            director.finished(director.actID, at: at(Double(round) * 40 + 3))
        }
        #expect(director.isAsleep)
        #expect(director.act == .asleep)
        director.finished(director.actID, at: at(130))
        // Stays asleep until somebody touches the screen.
        director.tick(at: at(9999))
        #expect(director.isAsleep)
        director.touched(at: at(10_000))
        #expect(!director.isAsleep)
        #expect(director.act == .wakeUp)
    }

    @Test func touchBetweenMovesKeepsHimAwake() {
        let director = ready()
        for round in 1...6 {
            director.tick(at: at(Double(round) * 100))
            director.finished(director.actID, at: at(Double(round) * 100 + 3))
            director.touched(at: at(Double(round) * 100 + 10))
        }
        #expect(!director.isAsleep)
    }

    @Test func fiveFastTapsAreEnough() {
        let director = ready()
        for tap in 0..<4 { director.tapped(at: at(Double(tap) * 0.3)) }
        #expect(director.act != .okayOkay)
        director.tapped(at: at(1.2))
        #expect(director.act == .okayOkay)
    }

    @Test func slowTapsAreNotFastTaps() {
        let director = ready()
        for tap in 0..<8 { director.tapped(at: at(Double(tap) * 2)) }
        #expect(director.act != .okayOkay)
    }

    @Test func enoughMovesAndShortBubbles() {
        #expect(AtlasAct.idleMoves.count >= 5)
        #expect(AtlasAct.tapReactions.count >= 6)
        let all = AtlasAct.idleMoves + AtlasAct.tapReactions
            + AtlasAct.winReactions + AtlasAct.lossReactions + AtlasAct.beatenReactions + AtlasAct.botWinReactions
            + AtlasAct.drawReactions + [.hello("Alex"), .happyLook, .asleep, .wakeUp, .okayOkay, .landing, .yoyo, .whirl, .celebrate, .nothingFound, .offline, .online, .listen]
        for act in all {
            #expect(!act.steps.isEmpty)
            #expect((act.bubble?.split(separator: " ").count ?? 0) <= 5)
        }
    }

    // MARK: Holding him

    @Test func shakingUpAndDown() {
        var drag = DragTracker()
        for y in [0, -20, -45, -20, 10, -20, -45, 0] { drag.move(to: CGSize(width: 2, height: y)) }
        #expect(drag.kind == .upAndDown)
    }

    @Test(arguments: [1.0, -1.0])
    func movingInACircle(direction: Double) {
        var drag = DragTracker()
        for step in 0...24 {
            let angle = Double(step) / 20 * 2 * .pi * direction
            drag.move(to: CGSize(width: cos(angle) * 40 - 40, height: sin(angle) * 40))
        }
        #expect(drag.kind == .circle)
    }

    @Test func movingSidewaysOrOnlyHoldingIsNothing() {
        var drag = DragTracker()
        #expect(drag.kind == .still)
        for x in [0, 20, 45, 20, -10, 20, 45] { drag.move(to: CGSize(width: x, height: 1)) }
        #expect(drag.kind == .still)
    }

    @Test func eachMoveHasItsOwnReaction() {
        let director = ready()
        for (move, act) in [(DragTracker.Move.still, AtlasAct.landing), (.upAndDown, .yoyo), (.circle, .whirl)] {
            director.grabbed(at: at(1))
            // Nothing else starts while he is held.
            #expect(director.act == nil)
            director.tick(at: at(500))
            #expect(director.act == nil)
            director.released(after: move, at: at(501))
            #expect(director.act == act)
            director.finished(director.actID, at: at(503))
        }
    }

    // MARK: After a game

    @Test(arguments: [GameOutcome.won, .lost, .beatAtlas, .lostToAtlas, .draw])
    func reactionChangesEveryGame(outcome: GameOutcome) {
        let director = AtlasDirector(random: { _ in 0 })
        var last: AtlasAct?
        for _ in 1...10 {
            let next = director.reaction(to: outcome)
            #expect(outcome.reactions.contains(next))
            #expect(next != last)
            last = next
        }
    }
}
