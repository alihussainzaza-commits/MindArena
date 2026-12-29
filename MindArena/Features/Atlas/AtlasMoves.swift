//
//  AtlasMoves.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The steps of every act. Each line is where Atlas goes next and how many seconds it takes.
extension AtlasAct {
    typealias Step = MotionStep<AtlasPose>

    // His face when motion is reduced. Then nothing else moves.
    var face: AtlasFace {
        switch self {
        case .hello, .arrival, .happyLook, .juggle, .dance, .win, .online, .celebrate, .littleDance, .bow, .landing, .balance, .thrown: .happy
        case .winJump, .winFlip, .yoyo, .clap, .highFive, .fistBump, .tickled, .welcomeBack: .laughing
        case .cheerUp, .hug, .humble, .shrug, .putMeBack: .kind
        case .faint, .whirl: .dizzy
        case .asleep, .nap: .asleep
        case .wakeUp, .knock, .antennaPop, .backflip: .surprised
        case .search, .nothingFound: .thinking
        case .giggle, .hide: .laughing
        case .spin, .okayOkay: .dizzy
        case .funnyFace: .silly
        case .loss, .listen: .kind
        case .offline: .defeated
        }
    }

    var steps: [Step] {
        let rest = Step(AtlasPose(face: .happy), 0.35)
        switch self {
        case .hello:
            // Peeks up from the bottom of the header, then waves.
            return [Step(AtlasPose(face: .surprised, y: 170), 0.05, .linear(duration: 0.01)),
                    Step(AtlasPose(face: .surprised, look: up, y: 105), 0.45),
                    Step(AtlasPose(face: .happy, y: 0), 0.4),
                    wave(165), wave(125), wave(165), wave(125), wave(165), rest]
        case .arrival:
            return [wave(165), wave(125), wave(165), wave(125), rest]
        case .happyLook:
            return [Step(AtlasPose(face: .laughing, antenna: 14, headTilt: 6, y: -8), 0.25),
                    Step(AtlasPose(face: .happy, antenna: -8, headTilt: -4), 0.25), rest]
        case .asleep:
            // Stays like this until the next touch. Nothing keeps moving, to save battery.
            return [Step(AtlasPose(face: .asleep, antenna: 24, headTilt: 9, headDrop: 10, squash: 0.97, prop: .sleep), 5)]
        case .wakeUp:
            return [Step(AtlasPose(face: .surprised, leftArm: 120, rightArm: 120, antenna: -14, y: -18), 0.25),
                    Step(AtlasPose(face: .surprised, squash: 0.92), 0.2), rest]

        case .knock:
            // Comes closer and knocks on the glass.
            let near = AtlasPose(face: .surprised, rightArm: 95, scale: 1.18)
            var knock = near
            knock.rightArm = 128
            knock.headTilt = 3
            return [Step(near, 0.35), Step(knock, 0.13), Step(near, 0.13), Step(knock, 0.13), Step(near, 0.13), Step(knock, 0.13),
                    Step(near, 0.4), Step(AtlasPose(face: .wink), 0.5), rest]
        case .nap:
            return [Step(AtlasPose(face: .neutral, headTilt: 5, headDrop: 6), 0.7),
                    Step(AtlasPose(face: .asleep, antenna: 24, headTilt: 10, headDrop: 12, prop: .sleep), 2.4),
                    Step(AtlasPose(face: .surprised, leftArm: 140, rightArm: 140, antenna: -18, y: -20), 0.25),
                    Step(AtlasPose(face: .surprised, look: left), 0.35), Step(AtlasPose(face: .surprised, look: right), 0.35), rest]
        case .juggle:
            var a = AtlasPose(face: .happy, look: up, leftArm: 130, rightArm: 110, prop: .juggle)
            var b = a
            b.leftArm = 110; b.rightArm = 130; b.headTilt = 3
            a.headTilt = -3
            return [Step(a, 0.4), Step(b, 0.4), Step(a, 0.4), Step(b, 0.4), Step(a, 0.4), Step(b, 0.4), rest]
        case .search:
            return [Step(AtlasPose(face: .thinking, look: left, rightArm: 110, headTilt: -8, prop: .magnifier), 0.8),
                    Step(AtlasPose(face: .thinking, look: right, rightArm: 110, headTilt: 8, prop: .magnifier), 0.9),
                    Step(AtlasPose(face: .surprised, rightArm: 110, scale: 1.12, prop: .magnifier), 0.7), rest]
        case .dance:
            return danceSteps(face: .happy) + [rest]

        case .giggle:
            return [shake(-5), shake(5), shake(-5), shake(5), shake(-4), shake(4), rest]
        case .spin:
            return [Step(AtlasPose(face: .surprised, turn: 360), 0.5, .easeInOut(duration: 0.5)),
                    Step(AtlasPose(face: .dizzy, headTilt: 8, turn: 360, prop: .stars), 0.5),
                    Step(AtlasPose(face: .dizzy, headTilt: -8, turn: 360, prop: .stars), 0.5),
                    Step(AtlasPose(face: .kind, turn: 360), 0.4),
                    Step(AtlasPose(face: .happy), 0.02, .linear(duration: 0))]
        case .hide:
            return [Step(AtlasPose(face: .surprised, y: 170), 0.3), Step(AtlasPose(face: .thinking, y: 170), 0.5),
                    Step(AtlasPose(face: .surprised, look: up, y: 100), 0.4), Step(AtlasPose(face: .thinking, look: left, y: 100), 0.4),
                    Step(AtlasPose(face: .laughing, leftArm: 150, rightArm: 150, y: -10), 0.4), rest]
        case .antennaPop:
            // The antenna flies up, he looks at it and catches it.
            return [Step(AtlasPose(face: .surprised, look: up, antennaLift: 74), 0.35),
                    Step(AtlasPose(face: .surprised, look: up, leftArm: 165, rightArm: 165, antenna: 40, antennaLift: 58), 0.45),
                    Step(AtlasPose(face: .laughing, leftArm: 165, rightArm: 165, y: -10), 0.25),
                    Step(AtlasPose(face: .happy, antenna: -10, squash: 0.94), 0.2), rest]
        case .funnyFace:
            return [Step(AtlasPose(face: .silly, leftArm: 140, rightArm: 140, antenna: 20, headTilt: -10), 0.5),
                    Step(AtlasPose(face: .silly, leftArm: 140, rightArm: 140, antenna: -20, headTilt: 10), 0.5),
                    Step(AtlasPose(face: .wink), 0.4), rest]
        case .backflip:
            return [Step(AtlasPose(face: .surprised, squash: 0.85), 0.18),
                    Step(AtlasPose(face: .happy, leftArm: 150, rightArm: 150, y: -46, flip: 200), 0.26, .easeOut(duration: 0.26)),
                    Step(AtlasPose(face: .happy, flip: 360), 0.24, .easeIn(duration: 0.24)),
                    Step(AtlasPose(face: .laughing, leftArm: 120, rightArm: 120, flip: 360, squash: 0.88), 0.2),
                    Step(AtlasPose(face: .happy, flip: 360), 0.3),
                    Step(AtlasPose(face: .happy), 0.02, .linear(duration: 0))]
        case .okayOkay:
            // Too many taps: he gets dizzy and sits down.
            let sitting = AtlasPose(face: .dizzy, headDrop: 14, y: 34, squash: 0.92, prop: .stars)
            var tired = sitting
            tired.face = .kind
            tired.prop = .none
            tired.leftArm = 70
            tired.rightArm = 70
            return [Step(AtlasPose(face: .dizzy, headTilt: -14, prop: .stars), 0.25), Step(AtlasPose(face: .dizzy, headTilt: 14, prop: .stars), 0.25),
                    Step(sitting, 0.9), Step(tired, 1.2), rest]

        case .celebrate:
            return [Step(AtlasPose(face: .laughing, leftArm: 160, rightArm: 160, y: -34, prop: .confetti), 0.3),
                    Step(AtlasPose(face: .laughing, leftArm: 120, rightArm: 120, squash: 0.9, prop: .confetti), 0.2),
                    Step(AtlasPose(face: .laughing, leftArm: 160, rightArm: 160, y: -24, prop: .confetti), 0.3),
                    Step(AtlasPose(face: .happy, prop: .confetti), 1.6), rest]
        case .win:
            return danceSteps(face: .laughing) + danceSteps(face: .happy) + [rest]
        case .winJump:
            // Three jumps, each one higher.
            let down = AtlasPose(face: .laughing, leftArm: 100, rightArm: 100, squash: 0.86)
            func up(_ height: Double) -> AtlasPose { AtlasPose(face: .laughing, leftArm: 165, rightArm: 165, y: -height) }
            return [Step(down, 0.15), Step(up(20), 0.22), Step(down, 0.16), Step(up(36), 0.25), Step(down, 0.16),
                    Step(up(54), 0.3), Step(down, 0.18), rest]
        case .winFlip:
            return AtlasAct.backflip.steps + [wave(165), wave(125), wave(165), rest]
        case .cheerUp:
            // Pumps his fist: you can do it.
            let low = AtlasPose(face: .kind, rightArm: 95, headTilt: 5)
            let high = AtlasPose(face: .happy, rightArm: 160, headTilt: 5, y: -8)
            return [Step(AtlasPose(face: .kind, headTilt: -6), 0.5), Step(low, 0.25), Step(high, 0.2), Step(low, 0.2), Step(high, 0.2),
                    Step(AtlasPose(face: .kind), 0.4)]
        case .hug:
            // Opens his arms and closes them.
            return [Step(AtlasPose(face: .kind, leftArm: 100, rightArm: 100, scale: 1.08), 0.5),
                    Step(AtlasPose(face: .happy, leftArm: -38, rightArm: -38, headTilt: 7, scale: 1.12), 0.45),
                    Step(AtlasPose(face: .happy, leftArm: -38, rightArm: -38, headTilt: -7, scale: 1.12), 0.6),
                    Step(AtlasPose(face: .kind), 0.4)]

        case .bow:
            // He lost, so he bows to the winner.
            return [Step(AtlasPose(face: .surprised), 0.45), Step(AtlasPose(face: .happy, leftArm: -30, rightArm: 60, headTilt: 0, headDrop: 24, squash: 0.9), 0.45),
                    Step(AtlasPose(face: .happy, leftArm: -30, rightArm: 60, headDrop: 24, squash: 0.9), 0.6), rest]
        case .faint:
            // Falls over, waits, and jumps up again.
            return [Step(AtlasPose(face: .surprised, leftArm: 120, rightArm: 120, y: -10), 0.35), Step(AtlasPose(face: .dizzy, turn: 14), 0.3),
                    Step(AtlasPose(face: .dizzy, x: 40, y: 26, turn: 84), 0.4, .easeIn(duration: 0.35)),
                    Step(AtlasPose(face: .dizzy, x: 40, y: 26, turn: 84, prop: .stars), 0.9),
                    Step(AtlasPose(face: .laughing, leftArm: 150, rightArm: 150, y: -18), 0.35), rest]
        case .clap:
            let open = AtlasPose(face: .laughing, leftArm: 60, rightArm: 60)
            let shut = AtlasPose(face: .laughing, leftArm: -48, rightArm: -48, y: -3)
            return [Step(open, 0.2)] + (0..<5).flatMap { _ in [Step(shut, 0.13), Step(open, 0.13)] } + [rest]
        case .littleDance:
            return danceSteps(face: .happy) + [Step(AtlasPose(face: .kind, rightArm: 70), 0.6), Step(AtlasPose(face: .kind), 0.3)]
        case .highFive:
            return [Step(AtlasPose(face: .happy, rightArm: 150, scale: 1.1), 0.4), Step(AtlasPose(face: .laughing, rightArm: 120, headTilt: 6, scale: 1.24), 0.14),
                    Step(AtlasPose(face: .laughing, rightArm: 160, scale: 1.06), 0.3), rest]
        case .humble:
            // Happy for a moment, then kind to the player.
            return [Step(AtlasPose(face: .happy, leftArm: 130, rightArm: 130, y: -14), 0.3), Step(AtlasPose(face: .kind, look: left, headTilt: -8), 0.6),
                    Step(AtlasPose(face: .kind, leftArm: 60, rightArm: 60, headTilt: 5), 0.6), Step(AtlasPose(face: .kind), 0.3)]

        case .shrug:
            // Looks at one player, then at the other, and can't choose.
            return [Step(AtlasPose(face: .thinking, look: left, headTilt: -8), 0.55), Step(AtlasPose(face: .thinking, look: right, headTilt: 8), 0.55),
                    Step(AtlasPose(face: .kind, leftArm: 85, rightArm: 85, y: -8), 0.3), Step(AtlasPose(face: .kind, leftArm: 85, rightArm: 85, headTilt: 7, y: -4), 0.7), rest]
        case .fistBump:
            // One bump for each player.
            return [Step(AtlasPose(face: .happy, leftArm: 40), 0.25), Step(AtlasPose(face: .laughing, leftArm: 100, headTilt: -6, x: -14, scale: 1.08), 0.16), Step(AtlasPose(face: .happy), 0.25),
                    Step(AtlasPose(face: .happy, rightArm: 40), 0.25), Step(AtlasPose(face: .laughing, rightArm: 100, headTilt: 6, x: 14, scale: 1.08), 0.16), rest]
        case .balance:
            // His arms are a scale that swings less and less until both sides are level.
            func scale(_ side: Double) -> AtlasPose { AtlasPose(face: .happy, leftArm: 90 + side, rightArm: 90 - side, antenna: side / 2, headTilt: side / 5) }
            return [Step(scale(45), 0.35), Step(scale(-45), 0.4), Step(scale(28), 0.35), Step(scale(-14), 0.3), Step(scale(0), 0.7), rest]

        case .landing:
            return [Step(AtlasPose(face: .surprised, squash: 0.86), 0.15), Step(AtlasPose(face: .happy, y: -8, squash: 1.05), 0.18), rest]
        case .yoyo:
            // Keeps bouncing after he was shaken up and down, a bit less every time.
            func high(_ y: Double) -> AtlasPose { AtlasPose(face: .laughing, leftArm: 165, rightArm: 165, y: -y, squash: 1.1) }
            func low(_ squash: Double) -> AtlasPose { AtlasPose(face: .laughing, leftArm: 40, rightArm: 40, y: 6, squash: squash) }
            return [Step(high(56), 0.24), Step(low(0.74), 0.2), Step(high(38), 0.22), Step(low(0.82), 0.18), Step(high(18), 0.18), Step(low(0.92), 0.16), rest]
        case .whirl:
            // Spins on by himself, then everything turns around him.
            return [Step(AtlasPose(face: .dizzy, leftArm: 95, rightArm: 95, turn: 720), 0.9, .easeOut(duration: 0.9)),
                    Step(AtlasPose(face: .dizzy, headTilt: 14, x: 10, turn: 720, prop: .stars), 0.4), Step(AtlasPose(face: .dizzy, headTilt: -14, x: -10, turn: 720, prop: .stars), 0.4),
                    Step(AtlasPose(face: .dizzy, headTilt: 8, turn: 720, prop: .stars), 0.4), Step(AtlasPose(face: .kind, turn: 720), 0.4),
                    Step(AtlasPose(face: .happy), 0.02, .linear(duration: 0))]
        case .tickled:
            // Still laughing after the finger is gone, then catches his breath.
            func wriggle(_ x: Double) -> Step {
                Step(AtlasPose(face: .laughing, leftArm: -30, rightArm: -30, antenna: x * 3, headTilt: x, x: x, turn: -x * 0.8), 0.12)
            }
            return [wriggle(-9), wriggle(9), wriggle(-9), wriggle(9), wriggle(-6), wriggle(6),
                    Step(AtlasPose(face: .laughing, headDrop: 6, squash: 0.94), 0.35), Step(AtlasPose(face: .happy, y: -5, squash: 1.03), 0.3), rest]
        case .thrown:
            // Up with waving arms, and down on his feet.
            func fly(_ left: Double, _ right: Double, _ y: Double) -> AtlasPose {
                AtlasPose(face: .surprised, look: y < -90 ? .zero : up, leftArm: left, rightArm: right, y: y, squash: 1.05)
            }
            return [Step(fly(165, 70, -62), 0.16, .easeOut(duration: 0.16)), Step(fly(70, 165, -92), 0.16, .easeOut(duration: 0.16)),
                    Step(fly(165, 70, -98), 0.14, .easeInOut(duration: 0.14)), Step(fly(70, 165, -70), 0.14, .easeIn(duration: 0.14)),
                    Step(fly(130, 130, 0), 0.16, .linear(duration: 0.16)),
                    Step(AtlasPose(face: .surprised, leftArm: 80, rightArm: 80, squash: 0.76), 0.16, .easeOut(duration: 0.12)),
                    Step(AtlasPose(face: .laughing, leftArm: 150, rightArm: 150, y: -6, squash: 1.04), 0.5), rest]
        case .putMeBack:
            // Opens his eyes slowly and asks nicely to be held again.
            return [Step(AtlasPose(face: .asleep, antenna: 16, headTilt: 9, headDrop: 8), 0.4), Step(AtlasPose(face: .surprised, look: left, headDrop: 2), 0.45),
                    Step(AtlasPose(face: .kind, look: up, leftArm: 125, rightArm: 125, headTilt: -7), 1.1), rest]
        case .welcomeBack:
            return [Step(AtlasPose(face: .surprised, squash: 0.86), 0.18),
                    Step(AtlasPose(face: .laughing, leftArm: 165, rightArm: 165, y: -44, squash: 1.05), 0.28, .easeOut(duration: 0.28)),
                    Step(AtlasPose(face: .laughing, leftArm: 110, rightArm: 110, squash: 0.84), 0.2, .easeIn(duration: 0.2)),
                    Step(AtlasPose(face: .laughing, leftArm: 165, rightArm: 165, y: -20), 0.24), Step(AtlasPose(face: .laughing, squash: 0.92), 0.18),
                    wave(165), wave(125), wave(165), rest]
        case .loss:
            return [Step(AtlasPose(face: .kind, headTilt: -8), 0.6), Step(AtlasPose(face: .kind, rightArm: 70, headTilt: -8), 0.8),
                    Step(AtlasPose(face: .kind), 0.4)]
        case .nothingFound:
            return [Step(AtlasPose(face: .thinking, look: left, rightArm: 110, headTilt: -8, prop: .magnifier), 0.7),
                    Step(AtlasPose(face: .thinking, look: right, rightArm: 110, headTilt: 8, prop: .magnifier), 0.7),
                    // A shrug.
                    Step(AtlasPose(face: .kind, leftArm: 75, rightArm: 75, headTilt: 6, y: -4), 0.8),
                    Step(AtlasPose(face: .kind), 0.4)]
        case .offline:
            return [Step(AtlasPose(face: .surprised, leftArm: 75, rightArm: 75, prop: .cable), 0.6),
                    Step(AtlasPose(face: .defeated, leftArm: 75, rightArm: 75, headTilt: 5, prop: .cable), 0.4)]
        case .online:
            return [Step(AtlasPose(face: .surprised, leftArm: 60, rightArm: 60, prop: .cablePluggedIn), 0.5),
                    Step(AtlasPose(face: .laughing, leftArm: 150, rightArm: 150, y: -14, prop: .cablePluggedIn), 0.4), rest]
        case .listen:
            let nod = AtlasPose(face: .kind, headDrop: 9)
            return [Step(AtlasPose(face: .kind, headTilt: 9), 0.6), Step(nod, 0.22), Step(AtlasPose(face: .kind), 0.22),
                    Step(nod, 0.22), Step(AtlasPose(face: .kind), 0.3)]
        }
    }

    private var up: CGSize { CGSize(width: 0, height: -1) }
    private var left: CGSize { CGSize(width: -1, height: 0) }
    private var right: CGSize { CGSize(width: 1, height: 0) }

    private func wave(_ angle: Double) -> Step { Step(AtlasPose(face: .happy, rightArm: angle, headTilt: 3), 0.19) }

    private func shake(_ x: Double) -> Step {
        Step(AtlasPose(face: .laughing, leftArm: 50, rightArm: 50, antenna: x * 3, x: x), 0.11)
    }

    private func danceSteps(face: AtlasFace) -> [Step] {
        let a = AtlasPose(face: face, leftArm: 150, rightArm: 60, antenna: 12, headTilt: -8, x: -12, turn: -5)
        let b = AtlasPose(face: face, leftArm: 60, rightArm: 150, antenna: -12, headTilt: 8, x: 12, turn: 5)
        return [Step(a, 0.28), Step(b, 0.28), Step(a, 0.28), Step(b, 0.28)]
    }
}
