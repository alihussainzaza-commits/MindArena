//
//  ResultEffect.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The animation over the results. A win shoots confetti from both corners, a loss lets
// a few soft bubbles float up. It's drawn on one canvas, plays once and then it's gone.
struct ResultEffect: View {
    let isWin: Bool
    @ReducedMotion private var reduceMotion
    @State private var start = Date.now
    @State private var isOver = false

    private var length: Double { isWin ? 4 : 5 }

    var body: some View {
        if !reduceMotion && !isOver {
            TimelineView(.animation) { time in
                Canvas { context, size in
                    let seconds = time.date.timeIntervalSince(start)
                    if isWin {
                        drawConfetti(context, size, seconds)
                    } else {
                        drawBubbles(context, size, seconds)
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

#Preview("Win, then loss") {
    @Previewable @State var isWin = true
    Button(isWin ? "Show a loss" : "Show a win") { isWin.toggle() }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay { ResultEffect(isWin: isWin).id(isWin) }
        .maScreenBackground()
}
