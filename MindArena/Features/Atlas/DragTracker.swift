//
//  DragTracker.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// Follows the finger that holds Atlas and works out the move: up and down, left and right,
// in a circle, or not moving at all for a while.
// No views here, so it can be tested.
struct DragTracker: Equatable {
    enum Move: Equatable { case still, upAndDown, sideways, circle, comfy, thrown }

    private(set) var offset = CGSize.zero
    // All the turning added up, in radians. A full circle is about 6.3.
    private(set) var turned = 0.0
    // How often the finger went from up to down or back.
    private(set) var flips = 0
    // The same for left and right.
    private(set) var sideFlips = 0
    // -1 to 1, up is negative.
    private(set) var speed = 0.0
    // -1 to 1, left is negative.
    private(set) var sideSpeed = 0.0
    // Held still for so long that he closed his eyes.
    private(set) var isComfy = false

    private var stillSince: Date
    // Where the finger was in the last moments, to notice a throw.
    private struct Sample: Equatable {
        let point: CGSize
        let time: Date
    }
    private var recent: [Sample] = []
    private var lastPoint = CGSize.zero
    private var lastDirection: Double?

    // Small shakes of the finger don't count.
    private static let step = 9.0
    static let comfyAfter: TimeInterval = 5
    // He must go up this far in this time. Slower than that he is only put down.
    static let throwHeight = 50.0
    static let throwTime: TimeInterval = 0.15

    init(heldSince now: Date = .now) {
        stillSince = now
    }

    mutating func move(to point: CGSize, at now: Date = .now) {
        offset = point
        recent.removeAll { now.timeIntervalSince($0.time) > Self.throwTime }
        recent.append(Sample(point: point, time: now))
        let dx = point.width - lastPoint.width
        let dy = point.height - lastPoint.height
        guard (dx * dx + dy * dy).squareRoot() >= Self.step else { return }
        stillSince = now
        isComfy = false
        speed = min(max(dy / 30, -1), 1)
        sideSpeed = min(max(dx / 30, -1), 1)
        let direction = atan2(dy, dx)
        if let lastDirection {
            var change = direction - lastDirection
            if change > .pi { change -= 2 * .pi }
            if change < -.pi { change += 2 * .pi }
            if abs(change) > 2.3 {
                // Turned around.
                if abs(dy) > abs(dx) { flips += 1 } else { sideFlips += 1 }
                turned = 0
            } else {
                turned += change
            }
        }
        lastDirection = direction
        lastPoint = point
    }

    // Called every second. After 5 seconds without moving he forgets the rest and gets comfy.
    mutating func rest(at now: Date = .now) {
        guard !isComfy, now.timeIntervalSince(stillSince) >= Self.comfyAfter else { return }
        isComfy = true
        turned = 0
        flips = 0
        sideFlips = 0
        lastDirection = nil
    }

    var kind: Move {
        if isComfy { return .comfy }
        if abs(turned) > 5 { return .circle }
        guard max(flips, sideFlips) >= 2 else { return .still }
        return sideFlips > flips ? .sideways : .upAndDown
    }

    // The move when the finger lets go. A quick push up throws him, but not after shaking him.
    func kindWhenReleased(at now: Date = .now) -> Move {
        guard kind == .still else { return kind }
        let isThrown = recent.contains { sample in
            let height = sample.point.height - offset.height
            return now.timeIntervalSince(sample.time) <= Self.throwTime
                && height >= Self.throwHeight && height > abs(sample.point.width - offset.width)
        }
        return isThrown ? .thrown : .still
    }

    // How Atlas looks while he is held. The numbers are in his own 230 high space.
    func pose(size: CGFloat, reduceMotion: Bool) -> AtlasPose {
        var pose = AtlasPose()
        switch kind {
        case .still, .thrown: pose.face = .surprised
        case .upAndDown, .sideways: pose.face = .laughing
        case .comfy: pose.face = .asleep
        case .circle: pose.face = .dizzy
        }
        guard !reduceMotion else { return pose }
        let scale = 230 / size
        // He stays close to his place, so he never covers a button.
        pose.x = min(max(offset.width, -46), 22) * scale
        pose.y = min(max(offset.height, -46), 14) * scale
        switch kind {
        case .still, .thrown:
            pose.leftArm = 70
            pose.rightArm = 70
            pose.headTilt = min(max(offset.width / 4, -12), 12)
        case .upAndDown:
            // The arms fly the other way and he gets longer.
            pose.leftArm = 90 + speed * 75
            pose.rightArm = 90 + speed * 75
            pose.squash = 1 + abs(speed) * 0.14
            pose.antenna = speed * 20
        case .sideways:
            // Holds his tummy and wriggles away from the finger.
            pose.leftArm = -30
            pose.rightArm = -30
            pose.turn = -sideSpeed * 10
            pose.headTilt = sideSpeed * 10
            pose.antenna = -sideSpeed * 22
        case .comfy:
            pose.leftArm = 4
            pose.rightArm = 4
            pose.antenna = 22
            pose.headTilt = 9
            pose.headDrop = 9
        case .circle:
            pose.leftArm = 100
            pose.rightArm = 100
            pose.turn = turned * 180 / .pi
        }
        return pose
    }
}
