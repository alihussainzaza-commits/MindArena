//
//  CharacterCard.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// A quarter circle in the bottom corner. At 1 it has grown over the whole card.
struct CornerCircle: Shape {
    let radius: CGFloat
    var growth: Double

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let full = (rect.width * rect.width + rect.height * rect.height).squareRoot()
        let size = radius + (full - radius) * growth
        return Path(ellipseIn: CGRect(x: rect.maxX - size, y: rect.maxY - size, width: size * 2, height: size * 2))
    }
}

// The card of a game mode or a category. All of them use this one.
struct CharacterCard: View {
    let title: String
    var line: String?
    let button: String
    let kind: CharacterKind
    var isWide = false
    var isMain = false
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            CharacterCardFace(title: title, line: line, button: button, kind: kind,
                              isWide: isWide, isMain: isMain, isOpen: isOpen)
        }
        .buttonStyle(.pressable)
    }
}

// The look of the card, also for normal links. When it opens, the corner colour
// grows over it while the character does its move.
struct CharacterCardFace: View {
    let title: String
    var line: String?
    let button: String
    let kind: CharacterKind
    // Wide cards have the character next to the text, the others below it.
    var isWide = false
    var isMain = false
    // Set by the page: true while this card is opening or its page is open.
    var isOpen = false

    @ReducedMotion private var reduceMotion
    @State private var pose = CharacterPose()
    @State private var growth = 0.0
    // Changes every time the character should move.
    @State private var moves: [MotionStep<CharacterPose>] = []
    @State private var moveID = 0

    private var characterSize: CGFloat { isMain ? 118 : isWide ? 62 : 56 }
    private var radius: CGFloat { isMain ? 160 : isWide ? 116 : 92 }

    var body: some View {
        texts(title: Color.ma.textPrimary, line: Color.ma.textMuted)
            .background { CornerCircle(radius: radius, growth: growth).fill(kind.color) }
            // The same text in dark, only where the colour is, so it can always be read.
            .overlay {
                texts(title: kind.textColor, line: kind.textColor)
                    .mask { CornerCircle(radius: radius, growth: growth) }
                    .accessibilityHidden(true)
            }
            .overlay(alignment: .bottomTrailing) {
                CharacterView(kind: kind, size: characterSize, pose: pose)
                    .padding(.trailing, isMain ? MASpacing.lg : MASpacing.md)
                    .padding(.bottom, isMain ? 0 : MASpacing.md)
            }
            .cardSurface(radius: MARadius.lg)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([title, line].compactMap(\.self).joined(separator: ". "))
        .accessibilityAddTraits(.isButton)
        .onChange(of: isOpen) { _, isOpen in
            guard !reduceMotion else { return }
            // Coming back, it waits until the page has zoomed into the card.
            withAnimation(isOpen ? .easeIn(duration: 0.25) : .spring(duration: 0.45, bounce: 0.15).delay(0.25)) {
                growth = isOpen ? 1 : 0
            }
            moves = isOpen ? kind.move : CharacterKind.landing
            moveID += 1
        }
        .task(id: moveID) {
            guard moveID > 0 else { return }
            await playMotion(moves) { pose = $0 }
            // Without an animation, so a full turn doesn't spin back.
            pose = CharacterPose()
        }
    }

    private func texts(title titleColor: Color, line lineColor: Color) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            Text(title)
                .font(isMain ? .system(.title2, design: .rounded).weight(.heavy) : MAFont.section)
                .foregroundStyle(titleColor)
            if let line {
                Text(line)
                    .font(MAFont.caption)
                    .foregroundStyle(lineColor)
            }
            Spacer(minLength: MASpacing.md)
            Text(button)
                .font(MAFont.rowTitle)
                .foregroundStyle(isMain ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                .padding(.horizontal, MASpacing.lg)
                .padding(.vertical, 7)
                .background(isMain ? Color.ma.primary : Color.ma.bgHighlight, in: Capsule())
        }
        .multilineTextAlignment(.leading)
        .padding(MASpacing.lg)
        .padding(.trailing, isMain ? 110 : isWide ? 60 : 0)
        .frame(maxWidth: .infinity, minHeight: isMain ? 146 : isWide ? 116 : 146, maxHeight: .infinity, alignment: .topLeading)
    }
}

extension CharacterKind {
    // Text on the character's colour. The players' colour is soft, so it keeps the normal text.
    var textColor: Color { self == .players ? Color.ma.textPrimary : Color.ma.textOnPrimary }
}

extension View {
    // For the page behind a card: it zooms out of the card, and back into it.
    func opensFromCard(id: String, in namespace: Namespace.ID) -> some View {
        modifier(CardPageTransition(id: id, namespace: namespace))
    }
}

// iOS keeps a still picture of a page that goes back. So with the back button the colour
// grows over the header first, and then the page zooms into the card with the same colour.
private struct CardPageTransition: ViewModifier {
    let id: String
    let namespace: Namespace.ID
    @ReducedMotion private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var isGoingBack = false

    func body(content: Content) -> some View {
        if !reduceMotion {
            content
                .environment(\.opensFromCard, true)
                .environment(\.isGoingBackToCard, isGoingBack)
                .navigationBarBackButtonHidden()
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Back", systemImage: "chevron.backward", action: goBack)
                            // Dark or light like Apple's own back button.
                            .tint(Color.ma.textPrimary)
                    }
                }
                .navigationTransition(.zoom(sourceID: id, in: namespace))
        } else if #available(iOS 27.0, *) {
            content.navigationTransition(.crossFade)
        } else {
            content
        }
    }

    private func goBack() {
        guard !isGoingBack else { return }
        withAnimation(.easeIn(duration: 0.2)) { isGoingBack = true }
        Task {
            try? await Task.sleep(for: .seconds(0.2))
            dismiss()
        }
    }
}

// Two cards next to each other. The last one is wide when it's alone.
// With very large text every card gets its own row.
struct CardRows<Item: Identifiable, Card: View>: View {
    let items: [Item]
    @ViewBuilder let card: (Item, Bool) -> Card
    @Environment(\.dynamicTypeSize) private var typeSize

    private var rows: [[Item]] {
        let count = typeSize.isAccessibilitySize ? 1 : 2
        return stride(from: 0, to: items.count, by: count).map { Array(items[$0..<min($0 + count, items.count)]) }
    }

    var body: some View {
        VStack(spacing: MASpacing.md) {
            ForEach(rows, id: \.first?.id) { row in
                HStack(spacing: MASpacing.md) {
                    ForEach(row) { card($0, row.count == 1) }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

#Preview("Card · tap it") {
    @Previewable @State var isOpen = false
    VStack {
        CharacterCard(title: "Memory", line: "Find matching pairs", button: "Play", kind: .cards, isOpen: isOpen) { isOpen.toggle() }
        CharacterCard(title: "Multiplayer", button: "Play", kind: .players, isMain: true, isOpen: isOpen) { isOpen.toggle() }
    }
    .padding()
    .maScreenBackground()
    .preferredColorScheme(.dark)
}
