//
//  CardSurface.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

extension EnvironmentValues {
    // True while the button around a card is pressed.
    @Entry var isCardPressed = false
}

// The look of every card and button: a filled shape on a solid edge.
// When it's pressed it moves down onto the edge.
struct CardSurface: ViewModifier {
    let fill: Color
    var radius: CGFloat = MARadius.md
    var edge: Color = Color.ma.edge
    var outline: Color?
    @Environment(\.isCardPressed) private var isPressed

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }

    func body(content: Content) -> some View {
        content
            .background(fill)
            .clipShape(shape)
            .overlay {
                if let outline { shape.strokeBorder(outline, lineWidth: 2.5) }
            }
            .offset(y: isPressed ? MASize.edge : 0)
            .background(shape.fill(edge).offset(y: MASize.edge))
            .padding(.bottom, MASize.edge)
            .motion(.spring(duration: 0.2, bounce: 0.3), value: isPressed)
    }
}

extension View {
    func cardSurface(_ fill: Color = Color.ma.bgSurface, radius: CGFloat = MARadius.md,
                     edge: Color = Color.ma.edge) -> some View {
        modifier(CardSurface(fill: fill, radius: radius, edge: edge))
    }

    // Orange outline and edge for the chosen one.
    func cardSurface(selected: Bool, fill: Color = Color.ma.bgSurface, selectedFill: Color = Color.ma.primaryTint,
                     radius: CGFloat = MARadius.md) -> some View {
        modifier(CardSurface(fill: selected ? selectedFill : fill, radius: radius,
                             edge: selected ? Color.ma.primaryEdge : Color.ma.edge,
                             outline: selected ? Color.ma.primary : nil))
    }

    // An animation that is skipped with reduced motion.
    func motion<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(MotionModifier(animation: animation, value: value))
    }
}

private struct MotionModifier<V: Equatable>: ViewModifier {
    let animation: Animation
    let value: V
    @ReducedMotion private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : animation, value: value)
    }
}

// Tells the card inside that it's pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.isCardPressed, configuration.isPressed)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: PressableStyle { PressableStyle() }
}

#Preview("Cards · light") {
    VStack(spacing: MASpacing.lg) {
        Text("Card").frame(maxWidth: .infinity).padding().cardSurface()
        Text("Chosen").frame(maxWidth: .infinity).padding().cardSurface(selected: true)
        Button {} label: { Text("Press me").frame(maxWidth: .infinity).padding().cardSurface() }
            .buttonStyle(.pressable)
    }
    .foregroundStyle(Color.ma.textPrimary)
    .padding()
    .maScreenBackground()
    .preferredColorScheme(.light)
}
