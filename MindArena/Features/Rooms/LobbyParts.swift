//
//  LobbyParts.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

extension PlayerBlob {
    // The same player always gets the same colour. Orange is kept for the user.
    static func color(for id: String) -> Color {
        let colors = [Color.ma.reasoning, Color.ma.general, Color.ma.language, Color.ma.memory, Color.ma.creativity]
        return colors[id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % colors.count]
    }
}

// The room code, one tile for each character.
struct CodeTiles: View {
    let code: String

    var body: some View {
        HStack(spacing: MASpacing.sm) {
            ForEach(Array(code.enumerated()), id: \.offset) { _, character in
                Text(String(character))
                    .font(.system(.title, design: .rounded).weight(.heavy))
                    .minimumScaleFactor(0.4)
                    .lineLimit(1)
                    .foregroundStyle(Color.ma.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .cardSurface(Color.ma.bgHighlight, radius: MARadius.tile)
            }
        }
        .frame(maxWidth: 420)
        .accessibilityElement()
        .accessibilityLabel(Text("Room code \(code)").speechSpellsOutCharacters())
    }
}

// Every seat of the room. New players drop into the empty ones.
struct SeatGrid: View {
    let players: [RoomPlayer]
    let seats: Int
    // The user's own player, with the colour they picked.
    let myID: String
    var myColor: Color = Color.ma.primary
    // Only the host can remove someone.
    var onRemove: ((RoomPlayer) -> Void)?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ReducedMotion private var reduceMotion

    // Big rooms get three small seats in a row.
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : seats > 6 && typeSize < .xxLarge ? 3 : 2
        return Array(repeating: GridItem(.flexible(), spacing: MASpacing.md), count: count)
    }

    private var isSmall: Bool { columns.count == 3 }

    var body: some View {
        LazyVGrid(columns: columns, spacing: MASpacing.md) {
            ForEach(0..<max(seats, players.count), id: \.self) { index in
                ZStack {
                    EmptySeat()
                    if index < players.count {
                        seat(players[index])
                            .id(players[index].id)
                            .transition(reduceMotion ? .opacity : .offset(y: -90).combined(with: .opacity))
                    }
                }
                .frame(minHeight: isSmall ? 104 : 124)
            }
        }
        .motion(.spring(duration: 0.5, bounce: 0.4), value: players.map(\.id))
    }

    private func seat(_ player: RoomPlayer) -> some View {
        let isMe = player.id == myID
        return VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .top, spacing: 2) {
                Text(isMe ? "\(player.nickname) (you)" : player.nickname)
                    .font(isSmall ? MAFont.caption.weight(.bold) : MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                    .lineLimit(2)
                if LevelReward.arenaMaster.isUnlocked(atLevel: player.level) {
                    Image(systemName: "crown.fill")
                        .font(.caption)
                        .foregroundStyle(Color.ma.gold)
                        .accessibilityLabel("MindArena Master")
                }
                Spacer(minLength: 0)
            }
            Text("Level \(player.level)")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
            Spacer(minLength: MASpacing.sm)
            Label(player.isReady ? "Ready" : "Not ready", systemImage: player.isReady ? "checkmark" : "clock")
                .font(MAFont.caption.weight(.bold))
                .labelStyle(.titleOnly)
                .foregroundStyle(player.isReady ? Color.ma.textCorrect : Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .bottomTrailing) {
            PlayerBlob(color: isMe ? myColor : PlayerBlob.color(for: player.id), size: isSmall ? 34 : 50, isOpen: isMe,
                       hasGoldRing: LevelReward.mastermind.isUnlocked(atLevel: player.level))
                .padding(.trailing, MASpacing.md)
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
        .overlay(alignment: .topTrailing) {
            if let onRemove, !isMe {
                Button { onRemove(player) } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Color.ma.textError)
                        .frame(width: MASize.hitTarget, height: MASize.hitTarget)
                }
                .accessibilityLabel("Remove \(player.nickname)")
            }
        }
    }
}

private struct EmptySeat: View {
    var body: some View {
        RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
            .strokeBorder(Color.ma.borderInk, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
            .padding(.bottom, MASize.edge)
            .accessibilityHidden(true)
    }
}

// Small seats on a room card: who is in and how many places are free.
struct SeatDots: View {
    let players: [RoomPlayer]
    let seats: Int
    private let most = 6

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<min(seats, most), id: \.self) { index in
                if index < players.count {
                    PlayerBlob(color: PlayerBlob.color(for: players[index].id), size: 26)
                } else {
                    Circle().strokeBorder(Color.ma.borderInk, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        .frame(width: 26, height: 26)
                }
            }
            if seats > most {
                Text("+\(seats - most)")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .accessibilityHidden(true)
    }
}

// Two choices next to each other, like Play and Monitor.
struct OptionCards: View {
    struct Option: Identifiable {
        let title: String
        var character: CharacterKind?
        var isSelected: Bool
        let select: () -> Void
        var id: String { title }
    }

    let options: [Option]

    var body: some View {
        HStack(spacing: MASpacing.md) {
            ForEach(options) { option in
                Button(action: option.select) {
                    Text(option.title)
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                        .padding(MASpacing.md)
                        .frame(maxWidth: .infinity, minHeight: 84, alignment: .topLeading)
                        .overlay(alignment: .bottomTrailing) {
                            if let character = option.character {
                                CharacterView(kind: character, size: 40)
                                    .padding(MASpacing.sm)
                            }
                        }
                        .cardSurface(selected: option.isSelected)
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(option.isSelected ? .isSelected : [])
            }
        }
    }
}

#Preview("Seats · light") {
    @Previewable @State var count = 2
    ScrollView {
        VStack(spacing: MASpacing.lg) {
            CodeTiles(code: "K7PQ2M")
            SeatGrid(players: Array(SeedData.roomRegulars.prefix(count)), seats: 4, myID: SeedData.roomRegulars[0].id) { _ in }
            SeatGrid(players: Array(SeedData.roomRegulars.prefix(count)), seats: 10, myID: "")
            Button("Join") { count += 1 }
        }
        .padding()
    }
    .maScreenBackground()
    .preferredColorScheme(.light)
}
