//
//  CharacterView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The little friends on the cards. Each one belongs to a category or a game mode.
enum CharacterKind: Hashable {
    case puzzle, cards, bulb, book, globe, trophy, dice, atlas, players

    init(category: CategoryToken) {
        switch category {
        case .reasoning: self = .puzzle
        case .memory: self = .cards
        case .creativity: self = .bulb
        case .language: self = .book
        case .general: self = .globe
        }
    }

    // The colour of the card corner behind it.
    var color: Color {
        switch self {
        case .puzzle: Color.ma.reasoning
        case .cards: Color.ma.memory
        case .bulb, .atlas: Color.ma.creativity
        case .book, .dice: Color.ma.language
        case .globe, .trophy: Color.ma.general
        case .players: Color.ma.headerGlow
        }
    }
}

// Where the parts of a character are. Every character only uses a few of these.
struct CharacterPose: Equatable {
    var turn = 0.0
    var jump = 0.0
    var scale = 1.0
    var squash = 1.0
    // Degrees around the vertical axis, for the cards.
    var flip = 0.0
    // 0 to 1: the light of the bulb and the shine of the trophy.
    var glow = 0.0
    // 1 is open, 0 is closed.
    var open = 1.0
    // How far the globe has turned, 0 to 1.
    var spin = 0.0
    // One value for each player, so they can hop one after another.
    var hops = [0.0, 0.0, 0.0]
    var wave = 12.0
}

extension CharacterKind {
    // The short move when its card is tapped.
    var move: [MotionStep<CharacterPose>] {
        switch self {
        case .puzzle, .dice:
            [.init(.init(turn: 200, jump: 14, scale: 1.1), 0.16), .init(.init(turn: 360, scale: 0.92), 0.16), .init(.init(turn: 360), 0.15)]
        case .cards:
            [.init(.init(scale: 1.08, flip: 180), 0.22), .init(.init(flip: 360), 0.24)]
        case .bulb:
            [.init(.init(scale: 0.94, glow: 0.2), 0.1), .init(.init(jump: 6, scale: 1.1, glow: 1), 0.25), .init(.init(glow: 0.7), 0.15)]
        case .book:
            [.init(.init(scale: 1.05, open: 0.15), 0.2), .init(.init(scale: 1.08, open: 1.1), 0.18), .init(.init(), 0.12)]
        case .globe:
            [.init(.init(scale: 1.08, spin: 1), 0.4, .easeInOut(duration: 0.4)), .init(.init(spin: 1), 0.1)]
        case .trophy:
            [.init(.init(jump: 18, scale: 1.08, glow: 1), 0.2), .init(.init(squash: 0.9, glow: 1), 0.14), .init(.init(), 0.15)]
        case .atlas:
            [.init(.init(scale: 1.05, wave: 165), 0.16), .init(.init(scale: 1.05, wave: 130), 0.12), .init(.init(wave: 165), 0.12), .init(.init(wave: 150), 0.1)]
        case .players:
            [.init(.init(hops: [14, 0, 0]), 0.12), .init(.init(hops: [0, 16, 0]), 0.12), .init(.init(hops: [0, 0, 14]), 0.12), .init(.init(), 0.12)]
        }
    }

    // A small bounce when the player comes back to the card.
    static let landing: [MotionStep<CharacterPose>] = [
        .init(.init(), 0.35), .init(.init(jump: 10, squash: 1.06), 0.14), .init(.init(squash: 0.88), 0.12), .init(.init(), 0.25)
    ]
}

// Draws a character in a square. It's decoration, so VoiceOver skips it.
struct CharacterView: View {
    let kind: CharacterKind
    var size: CGFloat = 56
    var pose = CharacterPose()

    var body: some View {
        figure
            .frame(width: size, height: size)
            .scaleEffect(x: 2 - pose.squash, y: pose.squash, anchor: .bottom)
            .rotationEffect(.degrees(pose.turn))
            .scaleEffect(pose.scale)
            .offset(y: -pose.jump * size / 60)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var figure: some View {
        switch kind {
        case .puzzle: puzzle
        case .cards: cards
        case .bulb: bulb
        case .book: book
        case .globe: globe
        case .trophy: trophy
        case .dice: dice
        case .atlas: AtlasFigure(pose: AtlasPose(face: .happy, rightArm: pose.wave), size: size, style: .cream)
        case .players: players
        }
    }

    private var puzzle: some View {
        ZStack {
            Circle().fill(Color.ma.cream).frame(width: size * 0.3).offset(y: -size * 0.36)
            Circle().fill(Color.ma.cream).frame(width: size * 0.3).offset(x: size * 0.36)
            RoundedRectangle(cornerRadius: size * 0.1, style: .continuous).fill(Color.ma.cream)
                .frame(width: size * 0.68, height: size * 0.68)
            SmileFace(size: size * 0.46).offset(y: size * 0.04)
        }
    }

    private var cards: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous).fill(Color.ma.cardBack)
                .overlay { Image(systemName: "star.fill").font(.system(size: size * 0.26)).foregroundStyle(Color.ma.memory) }
                .frame(width: size * 0.54, height: size * 0.7)
                .rotation3DEffect(.degrees(-pose.flip), axis: (0, 1, 0), perspective: 0.4)
                .rotationEffect(.degrees(-12))
                .offset(x: -size * 0.2, y: size * 0.02)
            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous).fill(Color.ma.cream)
                .frame(width: size * 0.56, height: size * 0.72)
                .overlay { SmileFace(size: size * 0.42) }
                .rotation3DEffect(.degrees(pose.flip), axis: (0, 1, 0), perspective: 0.4)
                .rotationEffect(.degrees(8))
                .offset(x: size * 0.14)
        }
    }

    private var bulb: some View {
        ZStack {
            Circle().fill(Color.ma.accent.opacity(0.75)).frame(width: size * 1.05)
                .scaleEffect(0.6 + pose.glow * 0.4).opacity(pose.glow)
            VStack(spacing: size * 0.02) {
                Circle().fill(Color.ma.cream).frame(width: size * 0.7, height: size * 0.7)
                    .overlay { SmileFace(size: size * 0.46) }
                Capsule().fill(Color.ma.textOnPrimary).frame(width: size * 0.34, height: size * 0.1)
                Capsule().fill(Color.ma.textOnPrimary).frame(width: size * 0.24, height: size * 0.07)
            }
        }
    }

    private var book: some View {
        ZStack {
            HStack(spacing: 0) {
                page(anchor: .bottomTrailing, angle: 6)
                page(anchor: .bottomLeading, angle: -6)
            }
            SmileFace(size: size * 0.5)
        }
    }

    private func page(anchor: UnitPoint, angle: Double) -> some View {
        RoundedRectangle(cornerRadius: size * 0.07, style: .continuous).fill(Color.ma.cream)
            .frame(width: size * 0.45, height: size * 0.62)
            .rotationEffect(.degrees(angle), anchor: anchor)
            .scaleEffect(x: pose.open, anchor: anchor)
    }

    private var globe: some View {
        Circle().fill(Color.ma.reasoning)
            .overlay {
                // Two of each, so land comes in on one side while it leaves on the other.
                HStack(spacing: size * 0.35) {
                    ForEach(0..<4, id: \.self) { index in
                        Ellipse().fill(Color.ma.language)
                            .frame(width: size * 0.42, height: size * 0.3)
                            .offset(y: index.isMultiple(of: 2) ? -size * 0.27 : size * 0.3)
                    }
                }
                .fixedSize()
                .offset(x: size * (pose.spin * 1.54 - 0.635))
            }
            .clipShape(Circle())
            .overlay { SmileFace(size: size * 0.5) }
            .padding(size * 0.05)
    }

    private var trophy: some View {
        ZStack {
            HStack(spacing: size * 0.36) {
                Circle().stroke(Color.ma.cream, lineWidth: size * 0.08).frame(width: size * 0.28)
                Circle().stroke(Color.ma.cream, lineWidth: size * 0.08).frame(width: size * 0.28)
            }
            .offset(y: -size * 0.12)
            VStack(spacing: 0) {
                UnevenRoundedRectangle(topLeadingRadius: size * 0.06, bottomLeadingRadius: size * 0.3, bottomTrailingRadius: size * 0.3, topTrailingRadius: size * 0.06)
                    .fill(Color.ma.cream).frame(width: size * 0.6, height: size * 0.56)
                    .overlay { SmileFace(size: size * 0.42).offset(y: -size * 0.04) }
                Rectangle().fill(Color.ma.cream).frame(width: size * 0.12, height: size * 0.12)
                Capsule().fill(Color.ma.primary).frame(width: size * 0.46, height: size * 0.12)
            }
            Image(systemName: "sparkle")
                .font(.system(size: size * 0.4, weight: .black))
                .foregroundStyle(Color.ma.accent)
                .scaleEffect(pose.glow)
                .offset(x: size * 0.34, y: -size * 0.34)
        }
    }

    private var dice: some View {
        RoundedRectangle(cornerRadius: size * 0.2, style: .continuous).fill(Color.ma.cream)
            .frame(width: size * 0.78, height: size * 0.78)
            .overlay { SmileFace(size: size * 0.5) }
            .rotationEffect(.degrees(-8))
    }

    private var players: some View {
        HStack(alignment: .bottom, spacing: -size * 0.06) {
            PlayerBlob(color: Color.ma.reasoning, size: size * 0.36, height: size * 0.62).offset(y: -pose.hops[0])
            PlayerBlob(color: Color.ma.primary, size: size * 0.42, height: size * 0.86, isOpen: true, crown: Color.ma.general)
                .offset(y: -pose.hops[1]).zIndex(1)
            PlayerBlob(color: Color.ma.language, size: size * 0.36, height: size * 0.68).offset(y: -pose.hops[2])
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

// A player: a round shape with a face. The crown and the gold ring come from the level.
struct PlayerBlob: View {
    var color: Color = Color.ma.primary
    var size: CGFloat = 48
    var height: CGFloat?
    var isOpen = false
    var crown: Color?
    var hasGoldRing = false
    // Only the Atlas match sets this. nil keeps the usual smile.
    var mood: Mood?

    enum Mood { case neutral, happy, sad }

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: size / 2, bottomLeadingRadius: size * 0.1,
                               bottomTrailingRadius: size * 0.1, topTrailingRadius: size / 2, style: .continuous)
            .fill(color)
            .frame(width: size, height: height ?? size)
            .overlay(alignment: .top) {
                if let mood {
                    MoodFace(size: size * 0.62, mood: mood).padding(.top, size * 0.3)
                } else {
                    SmileFace(size: size * 0.62, isOpen: isOpen).padding(.top, size * 0.3)
                }
            }
            .overlay {
                if hasGoldRing {
                    UnevenRoundedRectangle(topLeadingRadius: size / 2, bottomLeadingRadius: size * 0.1,
                                           bottomTrailingRadius: size * 0.1, topTrailingRadius: size / 2, style: .continuous)
                        .strokeBorder(Color.ma.gold, lineWidth: max(3, size * 0.07))
                }
            }
            .overlay(alignment: .top) {
                if let crown {
                    CrownShape().fill(crown)
                        .frame(width: size * 0.66, height: size * 0.36)
                        .offset(y: -size * 0.3)
                }
            }
            .accessibilityHidden(true)
    }
}

// The player's face in the Atlas match: waiting, right or wrong.
private struct MoodFace: View {
    let size: CGFloat
    let mood: PlayerBlob.Mood

    var body: some View {
        VStack(spacing: size * 0.16) {
            HStack(spacing: size * 0.42) { eye; eye }
            switch mood {
            case .happy:
                UnevenRoundedRectangle(bottomLeadingRadius: size, bottomTrailingRadius: size)
                    .fill(Color.ma.textOnPrimary)
                    .frame(width: size * 0.42, height: size * 0.2)
            case .neutral:
                Capsule().fill(Color.ma.textOnPrimary)
                    .frame(width: size * 0.34, height: size * 0.09)
            case .sad:
                SmileShape(bend: -1)
                    .stroke(Color.ma.textOnPrimary, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                    .frame(width: size * 0.42, height: size * 0.12)
            }
        }
    }

    private var eye: some View {
        Circle().fill(Color.ma.textOnPrimary)
            .frame(width: size * 0.2, height: size * 0.2)
    }
}

#Preview("Characters · light") {
    let kinds: [CharacterKind] = [.puzzle, .cards, .bulb, .book, .globe, .trophy, .dice, .atlas, .players]
    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 16) {
        ForEach(kinds, id: \.self) { kind in
            CharacterView(kind: kind, size: 80)
                .padding(16)
                .background(kind.color, in: RoundedRectangle(cornerRadius: 24))
        }
        PlayerBlob(color: Color.ma.memory, size: 70, crown: Color.ma.accent, hasGoldRing: true)
    }
    .padding()
    .maScreenBackground()
    .preferredColorScheme(.light)
}
