//
//  CharacterParts.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// One moment of an animation: how the character looks, and how long it takes to get there.
struct MotionStep<Pose> {
    let pose: Pose
    let seconds: Double
    var animation: Animation

    // A soft spring unless something else is asked for.
    init(_ pose: Pose, _ seconds: Double, _ animation: Animation? = nil) {
        self.pose = pose
        self.seconds = seconds
        self.animation = animation ?? .spring(duration: max(seconds, 0.2), bounce: 0.25)
    }
}

// Plays the steps one after another. Stops when the task is cancelled.
@MainActor
func playMotion<Pose>(_ steps: [MotionStep<Pose>], set: (Pose) -> Void) async {
    for step in steps {
        guard !Task.isCancelled else { return }
        withAnimation(step.animation) { set(step.pose) }
        try? await Task.sleep(for: .seconds(step.seconds))
    }
}

// The bend of a smile. 1 is a smile, 0 a line and -1 a sad mouth.
struct SmileShape: Shape {
    var bend: Double

    var animatableData: Double {
        get { bend }
        set { bend = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let edge = rect.midY - rect.height / 2 * bend
        path.move(to: CGPoint(x: rect.minX, y: edge))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: edge),
                          control: CGPoint(x: rect.midX, y: rect.midY + rect.height * 1.5 * bend))
        return path
    }
}

// The simple face of the category characters: two eyes and a smile.
struct SmileFace: View {
    var size: CGFloat
    var isOpen = false
    var eyesClosed = false

    var body: some View {
        VStack(spacing: size * 0.16) {
            HStack(spacing: size * 0.42) { eye; eye }
            if isOpen {
                UnevenRoundedRectangle(bottomLeadingRadius: size, bottomTrailingRadius: size)
                    .fill(Color.ma.textOnPrimary)
                    .frame(width: size * 0.42, height: size * 0.2)
            } else {
                SmileShape(bend: 1)
                    .stroke(Color.ma.textOnPrimary, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                    .frame(width: size * 0.42, height: size * 0.12)
            }
        }
    }

    private var eye: some View {
        Circle().fill(Color.ma.textOnPrimary)
            .frame(width: size * 0.2, height: size * 0.2)
            .scaleEffect(y: eyesClosed ? 0.15 : 1)
    }
}

// The lime (or yellow) crown of a winner.
struct CrownShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let points: [(Double, Double)] = [(0, 1), (0, 0.3), (0.27, 0.62), (0.5, 0), (0.73, 0.62), (1, 0.3), (1, 1)]
        path.addLines(points.map { CGPoint(x: rect.minX + rect.width * $0.0, y: rect.minY + rect.height * $0.1) })
        path.closeSubpath()
        return path
    }
}
