//
//  ResultEffect.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The animation over the results. A win shoots confetti from both corners, a loss lets
// a few soft bubbles float up. In a draw two teams fly in, meet in the middle and mix.
// It's drawn on one canvas, plays once and then it's gone.
struct ResultEffect: View {
    let outcome: MatchOutcome
    @ReducedMotion private var reduceMotion
    @State private var start = Date.now
    @State private var isOver = false

    private var length: Double { outcome == .lost ? 5 : 4 }

    var body: some View {
        if !reduceMotion && !isOver {
            TimelineView(.animation) { time in
                Canvas { context, size in
                    let seconds = time.date.timeIntervalSince(start)
                    switch outcome {
                    case .won: drawConfetti(context, size, seconds)
                    case .draw: drawMeeting(context, size, seconds)
                    case .lost: drawBubbles(context, size, seconds)
                    }
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { start = .now }
            .task {
                try? await Task.sleep(for: .seconds(length))
                isOver = true
            }
        }
    }

    // Always the same "random" number between 0 and 1 for a piece, so it keeps its own path.
    private func number(_ piece: Int, _ salt: Int) -> Double {
        let value = sin(Double(piece) * 12.9898 + Double(salt) * 78.233) * 43758.5453
        return value - value.rounded(.down)
    }

    private func drawConfetti(_ context: GraphicsContext, _ size: CGSize, _ seconds: Double) {
        let colors = [Color.ma.reasoning, Color.ma.memory, Color.ma.creativity, Color.ma.language, Color.ma.general, Color.ma.accent, Color.ma.primary]
        for piece in 0..<110 {
            // Two shots: the second one comes a bit later.
            let time = seconds - (piece.isMultiple(of: 3) ? 0.55 : 0) - number(piece, 1) * 0.15
            guard time > 0 else { continue }
            let isLeft = piece.isMultiple(of: 2)
            let side = (0.1 + number(piece, 2) * 0.85) * size.width * 0.75
            let up = (0.65 + number(piece, 3) * 0.6) * size.height * 1.05
            // Thrown up, slowed by the air, then falling.
            let slow = 1 - exp(-time * 1.9)
            let x = (isLeft ? 0 : size.width) + (isLeft ? 1 : -1) * side * slow + sin(time * 3 + Double(piece)) * 9
            let y = size.height * 0.95 - up * slow + 105 * time * time
            var pieceContext = context
            pieceContext.translateBy(x: x, y: y)
            pieceContext.rotate(by: .radians(time * (3 + number(piece, 4) * 5)))
            // Looks like paper turning over.
            pieceContext.scaleBy(x: 1, y: cos(time * (5 + number(piece, 5) * 6)))
            pieceContext.opacity = min(1, max(0, (length - seconds) / 0.8))
            let shape: Path = switch piece % 3 {
            case 0: Path(ellipseIn: CGRect(x: -5, y: -5, width: 10, height: 10))
            case 1: Path(roundedRect: CGRect(x: -4, y: -7, width: 8, height: 14), cornerRadius: 2)
            default: Path(roundedRect: CGRect(x: -3, y: -11, width: 6, height: 22), cornerRadius: 3)
            }
            pieceContext.fill(shape, with: .color(colors[piece % colors.count]))
        }
    }

    // Purple circles from the left and teal squares from the right, as many of each.
    private func drawMeeting(_ context: GraphicsContext, _ size: CGSize, _ seconds: Double) {
        let meetTime = 0.9
        let middle = CGPoint(x: size.width / 2, y: size.height * 0.36)
        let fade = min(1, max(0, (length - seconds) / 1))

        // A ring where they meet.
        let ringTime = seconds - meetTime
        if ringTime > 0 && ringTime < 0.9 {
            let radius = 20 + ringTime * size.width * 0.6
            let ring = Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2))
            context.stroke(ring, with: .color(Color.ma.general.opacity(1 - ringTime / 0.9)), lineWidth: 6)
        }

        for piece in 0..<70 {
            let isLeft = piece.isMultiple(of: 2)
            let time = seconds - number(piece, 1) * 0.25
            guard time > 0 else { continue }
            var x: Double
            var y: Double
            if time < meetTime {
                // Slow at first, then faster to the middle.
                let part = pow(time / meetTime, 2)
                let startX = isLeft ? -20 : size.width + 20
                let startY = middle.y + (number(piece, 2) - 0.5) * size.height * 0.5
                x = startX + (middle.x - startX) * part
                y = startY + (middle.y - startY) * part - sin(part * .pi) * 40
            } else {
                // Out again in every direction, both colours together, and slowly down.
                let after = time - meetTime
                let angle = number(piece, 3) * 2 * .pi
                let distance = (0.15 + number(piece, 4) * 0.5) * size.width * (1 - exp(-after * 2.4))
                x = middle.x + cos(angle) * distance
                y = middle.y + sin(angle) * distance + 42 * after * after
            }
            var pieceContext = context
            pieceContext.translateBy(x: x, y: y)
            pieceContext.rotate(by: .radians(time * (2 + number(piece, 5) * 3)))
            pieceContext.opacity = fade
            let radius = 5 + number(piece, 6) * 4
            let area = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
            let shape = isLeft ? Path(ellipseIn: area) : Path(roundedRect: area, cornerRadius: 3)
            pieceContext.fill(shape, with: .color(isLeft ? Color.ma.cardBack : Color.ma.language))
        }
    }

    private func drawBubbles(_ context: GraphicsContext, _ size: CGSize, _ seconds: Double) {
        for piece in 0..<16 {
            let time = seconds - number(piece, 1) * 1.4
            guard time > 0 else { continue }
            let radius = 7 + number(piece, 2) * 15
            let x = number(piece, 3) * size.width + sin(time * 1.4 + Double(piece)) * 14
            let y = size.height + radius - time * size.height * (0.16 + number(piece, 4) * 0.12)
            let part = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)
            let opacity = 0.4 * min(1, max(0, (length - seconds) / 1.2))
            context.fill(Path(ellipseIn: part), with: .color(Color.ma.reasoning.opacity(opacity * 0.6)))
            context.stroke(Path(ellipseIn: part), with: .color(Color.ma.reasoning.opacity(opacity)), lineWidth: 2)
        }
    }
}

#Preview("Draw, win and loss") {
    @Previewable @State var outcome = MatchOutcome.draw
    VStack(spacing: MASpacing.lg) {
        Button("Draw") { outcome = .draw }
        Button("Win") { outcome = .won }
        Button("Loss") { outcome = .lost }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .overlay { ResultEffect(outcome: outcome).id(outcome) }
    .maScreenBackground()
}
