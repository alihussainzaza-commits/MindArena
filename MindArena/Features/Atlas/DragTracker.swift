//
//  DragTracker.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// Follows the finger that holds Atlas and works out the move: up and down, or in a circle.
// No views here, so it can be tested.
struct DragTracker: Equatable {
    enum Move: Equatable { case still, upAndDown, circle }

    private(set) var offset = CGSize.zero
    // All the turning added up, in radians. A full circle is about 6.3.
    private(set) var turned = 0.0
    // How often the finger went from up to down or back.
    private(set) var flips = 0
    // -1 to 1, up is negative.
    private(set) var speed = 0.0

    private var lastPoint = CGSize.zero
    private var lastDirection: Double?

    // Small shakes of the finger don't count.
    private static let step = 9.0

    mutating func move(to point: CGSize) {
        offset = point
        let dx = point.width - lastPoint.width
        let dy = point.height - lastPoint.height
        guard (dx * dx + dy * dy).squareRoot() >= Self.step else { return }
        speed = min(max(dy / 30, -1), 1)
        let direction = atan2(dy, dx)
        if let lastDirection {
            var change = direction - lastDirection
            if change > .pi { change -= 2 * .pi }
            if change < -.pi { change += 2 * .pi }
            if abs(change) > 2.3 {
                // Turned around. Only counts when it went up or down, not sideways.
                if abs(dy) > abs(dx) { flips += 1 }
                turned = 0
            } else {
                turned += change
            }
        }
        lastDirection = direction
        lastPoint = point
    }

    var kind: Move {
        if abs(turned) > 5 { return .circle }
        return flips >= 2 ? .upAndDown : .still
    }

    // How Atlas looks while he is held. The numbers are in his own 230 high space.
    func pose(size: CGFloat, reduceMotion: Bool) -> AtlasPose {
        var pose = AtlasPose()
        switch kind {
        case .still: pose.face = .surprised
        case .upAndDown: pose.face = .laughing
        case .circle: pose.face = .dizzy
        }
        guard !reduceMotion else { return pose }
        let scale = 230 / size
        // He stays close to his place, so he never covers a button.
        pose.x = min(max(offset.width, -46), 22) * scale
        pose.y = min(max(offset.height, -46), 14) * scale
        switch kind {
        case .still:
            pose.leftArm = 70
            pose.rightArm = 70
            pose.headTilt = min(max(offset.width / 4, -12), 12)
        case .upAndDown:
            // The arms fly the other way and he gets longer.
            pose.leftArm = 90 + speed * 75
            pose.rightArm = 90 + speed * 75
            pose.squash = 1 + abs(speed) * 0.14
            pose.antenna = speed * 20
        case .circle:
            pose.leftArm = 100
            pose.rightArm = 100
            pose.turn = turned * 180 / .pi
        }
        return pose
    }
}
