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
            + AtlasAct.drawReactions + [.hello("Alex"), .arrival, .happyLook, .asleep, .wakeUp, .okayOkay, .landing, .yoyo, .whirl, .tickled, .thrown, .putMeBack, .welcomeBack, .celebrate, .nothingFound, .offline, .online, .listen]
        for act in all {
            #expect(!act.steps.isEmpty)
            #expect((act.bubble?.split(separator: " ").count ?? 0) <= 5)
        }
    }

    // MARK: After the loading screen

    private func behindSplash() -> AtlasDirector {
        let director = AtlasDirector(idleSeconds: 30, startsBehindSplash: true) { _ in 0 }
        director.appeared(name: "Alex", at: start)
        return director
    }

    @Test func nothingPlaysBeforeHeArrives() {
        let director = behindSplash()
        director.tick(at: at(100))
        director.touched(at: at(101))
        director.tapped(at: at(102))
        director.grabbed(at: at(103))
        #expect(director.act == nil && director.actID == 0)
        #expect(!director.isAsleep)
    }

    @Test func theWaveIsTheHelloOfThisLaunch() {
        let director = behindSplash()
        director.arrived(at: at(3))
        #expect(director.act == .arrival)
        #expect(AtlasAct.arrival.bubble == nil)
        director.finished(director.actID, at: at(4))
        // Calling it again does nothing.
        director.arrived(at: at(5))
        #expect(director.act == nil)
        director.disappeared()
        director.appeared(name: "Alex", at: at(10))
        #expect(director.act == .happyLook)
    }

    @Test func thirtySecondsStartWhenHeArrives() {
        let director = behindSplash()
        director.arrived(at: at(20))
        director.finished(director.actID, at: at(21))
        director.tick(at: at(49))
        #expect(director.act == nil)
        director.tick(at: at(51))
        #expect(director.act.map(AtlasAct.idleMoves.contains) == true)
    }

    // The app opened on another screen, like the welcome page.
    @Test func normalHelloWhenPlayHomeOpensLater() {
        let director = AtlasDirector(idleSeconds: 30, startsBehindSplash: true)
        director.arrived(at: start)
        #expect(director.act == nil)
        director.appeared(name: "Alex", at: at(60))
        #expect(director.act == .hello("Alex"))
    }

    @Test func welcomeAndWaveDoNotBothPlay() {
        let director = behindSplash()
        director.welcomed(name: "Sara", at: at(1))
        let welcome = director.actID
        director.arrived(at: at(2))
        #expect(director.act == .hello("Sara") && director.actID == welcome)
    }

    // MARK: Who comes first

    @Test func aTouchStopsAnIdleMoveButNotAReaction() {
        let director = ready()
        director.tick(at: at(30))
        #expect(director.act != nil)
        director.touched(at: at(31))
        #expect(director.act == nil)
        director.tapped(at: at(32))
        let reaction = director.act
        director.touched(at: at(32))
        #expect(reaction != nil && director.act == reaction)
    }

    // The page and Atlas both get the tap, in any order.
    @Test func aTapOnSleepingAtlasOnlyWakesHim() {
        let director = ready()
        for round in 1...3 {
            director.tick(at: at(Double(round) * 40))
            director.finished(director.actID, at: at(Double(round) * 40 + 3))
        }
        #expect(director.isAsleep)
        director.touched(at: at(200))
        director.tapped(at: at(200))
        #expect(director.act == .wakeUp)
    }

    @Test func cancelledDragLetsHimGo() {
        let director = ready()
        director.grabbed(at: at(1))
        director.dropped(at: at(10))
        #expect(director.act == nil)
        director.tick(at: at(39))
        #expect(director.act == nil)
        director.tick(at: at(41))
        #expect(director.act != nil)
        // Nothing to drop any more, so nothing is stopped.
        let id = director.actID
        director.dropped(at: at(42))
        #expect(director.actID == id)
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

    @Test func rubbingLeftAndRight() {
        var drag = DragTracker()
        #expect(drag.kind == .still)
        for x in [0, 20, 45, 20, -10, 20, 45] { drag.move(to: CGSize(width: x, height: 1)) }
        #expect(drag.kind == .sideways)
    }

    @Test func oneMoveToTheSideIsNothing() {
        var drag = DragTracker()
        for x in [0, 20, 45, 20, 0] { drag.move(to: CGSize(width: x, height: 1)) }
        #expect(drag.kind == .still)
    }

    // Moves the finger through these points, 0.04 seconds apart, and lets go after the last one.
    private func release(_ points: [(Double, Double)], every step: Double = 0.04, wait: Double = 0.02) -> DragTracker.Move {
        var drag = DragTracker(heldSince: start)
        for (index, point) in points.enumerated() {
            drag.move(to: CGSize(width: point.0, height: point.1), at: at(Double(index) * step))
        }
        return drag.kindWhenReleased(at: at(Double(points.count - 1) * step + wait))
    }

    @Test func aQuickPushUpThrowsHim() {
        let up = [(0.0, 0.0), (2.0, -30.0), (4.0, -65.0)]
        #expect(release(up) == .thrown)
        // Slowly, waiting before letting go, down or to the side is not a throw.
        #expect(release(up, every: 0.3) == .still)
        #expect(release(up, wait: 1) == .still)
        #expect(release([(0, 0), (2, 30), (4, 65)]) == .still)
        #expect(release([(0, 0), (60, -30), (120, -60)]) == .still)
        // Shaking him and letting go quickly is still shaking.
        #expect(release([(0, 0), (0, -40), (0, 0), (0, -40), (0, 0), (0, -65)]) == .upAndDown)
    }

    @Test func heldStillForFiveSecondsIsComfy() {
        var drag = DragTracker(heldSince: start)
        drag.move(to: CGSize(width: 30, height: 0), at: at(3))
        // A finger is never completely still.
        drag.move(to: CGSize(width: 32, height: 2), at: at(6))
        drag.rest(at: at(7))
        #expect(drag.kind == .still)
        drag.rest(at: at(8))
        #expect(drag.kind == .comfy)
        // Moving him opens his eyes again.
        drag.move(to: CGSize(width: 0, height: 0), at: at(9))
        #expect(drag.kind == .still)
    }

    @Test func eachMoveHasItsOwnReaction() {
        let director = ready()
        for (move, act) in [(DragTracker.Move.still, AtlasAct.landing), (.upAndDown, .yoyo), (.circle, .whirl), (.sideways, .tickled), (.thrown, .thrown), (.comfy, .putMeBack)] {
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

    // MARK: Leaving the app

    @Test func happyWhenTheUserIsBackAfterThirtySeconds() {
        let director = ready()
        director.leftApp(at: at(5))
        director.cameBack(at: at(34))
        #expect(director.act == nil)
        director.leftApp(at: at(40))
        director.cameBack(at: at(70))
        #expect(director.act == .welcomeBack)
        // Only once, and the 30 seconds start again.
        director.finished(director.actID, at: at(72))
        director.cameBack(at: at(200))
        #expect(director.act == nil)
        director.tick(at: at(101))
        #expect(director.act == nil)
    }

    @Test func welcomeBackIsNeverTogetherWithAHello() {
        let director = AtlasDirector(idleSeconds: 30)
        director.appeared(name: "Alex", at: start)
        director.leftApp(at: at(1))
        director.cameBack(at: at(60))
        #expect(director.act == .hello("Alex"))
    }

    @Test func welcomeBackTakesThePlaceOfAnIdleMove() {
        let director = ready()
        director.tick(at: at(30))
        director.leftApp(at: at(31))
        director.cameBack(at: at(90))
        #expect(director.act == .welcomeBack)
    }

    @Test func welcomeBackWakesHimUp() {
        let director = ready()
        for round in 1...3 {
            director.tick(at: at(Double(round) * 40))
            director.finished(director.actID, at: at(Double(round) * 40 + 3))
        }
        #expect(director.isAsleep)
        director.leftApp(at: at(200))
        director.cameBack(at: at(300))
        #expect(!director.isAsleep && director.act == .welcomeBack)
    }

    @Test func noWelcomeBackOnOtherPagesOrBehindTheSplash() {
        let director = ready()
        director.disappeared()
        director.leftApp(at: at(5))
        director.cameBack(at: at(100))
        #expect(director.act == nil)
        let waiting = behindSplash()
        waiting.leftApp(at: at(1))
        waiting.cameBack(at: at(100))
        #expect(waiting.act == nil)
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
