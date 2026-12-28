//
//  RoomComponents.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Scrolling screen with the standard page padding, kept readable-width on iPad.
struct RoomScreen<Content: View>: View {
    let navigationTitle: String
    // Screens with two columns use more of the iPad's width.
    var isWide = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.xl) {
                content()
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: isWide ? 1040 : MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle(navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Two columns on iPad, one under the other on iPhone. Very large text also
// gets one column so it isn't squeezed.
struct SideBySide<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    private var layout: AnyLayout {
        sizeClass == .regular && !typeSize.isAccessibilitySize
            ? AnyLayout(HStackLayout(alignment: .top, spacing: MASpacing.xl))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: MASpacing.xl))
    }

    var body: some View {
        layout {
            VStack(alignment: .leading, spacing: MASpacing.xl) { leading() }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            VStack(alignment: .leading, spacing: MASpacing.xl) { trailing() }
                .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}

// Items in a row, or one under the other when the text is very large.
struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat = MASpacing.md
    @ViewBuilder let content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: spacing, content: content)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: spacing, content: content)
        }
    }
}

// A list of cards: two per row on iPad, one on iPhone.
struct CardGrid<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var typeSize

    private var columns: [GridItem] {
        let count = sizeClass == .regular && !typeSize.isAccessibilitySize ? 2 : 1
        return Array(repeating: GridItem(.flexible(), spacing: MASpacing.md, alignment: .top), count: count)
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: MASpacing.md, content: content)
    }
}

// A section heading with an optional action on the right, e.g. "Open rooms · Refresh".
struct RoomSectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if let actionTitle, let action {
                TextLink(actionTitle, action: action)
            }
        }
    }
}

// Horizontally scrolling filter pills, e.g. All rooms / Reasoning / Memory.
struct FilterChipBar<T: Hashable>: View {
    let options: [T]
    let titleFor: (T) -> String
    @Binding var selection: T

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: MASpacing.sm) {
                ForEach(options, id: \.self) { option in
                    let isSelected = option == selection
                    Button {
                        selection = option
                    } label: {
                        Text(titleFor(option))
                            .font(MAFont.caption.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                            .padding(.horizontal, MASpacing.md)
                            .frame(minHeight: 36)
                            .background(isSelected ? Color.ma.primary : Color.ma.bgSurface)
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(isSelected ? Color.clear : Color.ma.borderInk, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
                }
            }
        }
    }
}

// A tinted note with an icon, used for rules and hints.
struct InfoNote: View {
    let text: String
    var icon: String = "info.circle"
    var tint: Color = Color.ma.highlight

    var body: some View {
        CardView(fill: Color.ma.bgSelected) {
            HStack(alignment: .top, spacing: MASpacing.md) {
                Image(systemName: icon)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(text)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// Coloured tile with the category icon.
struct CategoryIconTile: View {
    let category: CategoryToken
    var size: CGFloat = MASize.iconTile

    private var icon: String {
        SeedData.categories.first { $0.token == category }?.icon ?? "questionmark"
    }

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(Color.ma.textOnPrimary)
            .frame(width: size, height: size)
            .background(category.color)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
            .accessibilityHidden(true)
    }
}

// One room in the browser list. The whole card is tappable.
struct RoomCard: View {
    let room: GameRoom

    var body: some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(alignment: .top, spacing: MASpacing.md) {
                    CategoryIconTile(category: room.category)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(room.name)
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text("\(room.categoryName) · \(room.questionCount) questions · \(room.timerText)")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    Spacer()
                }
                AdaptiveStack {
                    Label("\(room.hostName)'s room", systemImage: "person")
                    Spacer()
                    Label("\(room.players.count)/\(room.maxPlayers) · \(room.status.title)",
                          systemImage: "person.2")
                }
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)

                Text(room.isFull ? "Room full" : "Join room")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: MASize.button)
                    .foregroundStyle(room.isFull ? Color.ma.textMuted : Color.ma.textOnPrimary)
                    .background(room.isFull ? Color.ma.bgDisabled : Color.ma.primary)
                    .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            }
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// A player in the lobby list. Ready state uses text and an icon, not just colour.
struct LobbyPlayerRow: View {
    let player: RoomPlayer
    var isCurrentUser: Bool = false

    var body: some View {
        AdaptiveStack {
            AvatarInitials(name: player.nickname, size: 40,
                           tint: isCurrentUser ? Color.ma.primary : Color.ma.reasoning,
                           hasGoldRing: LevelReward.mastermind.isUnlocked(atLevel: player.level))
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: MASpacing.xs) {
                    Text(isCurrentUser ? "\(player.nickname) (you)" : player.nickname)
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    if LevelReward.arenaMaster.isUnlocked(atLevel: player.level) {
                        Image(systemName: "crown.fill")
                            .font(.caption)
                            .foregroundStyle(Color.ma.general)
                            .accessibilityLabel("MindArena Master")
                    }
                }
                Text("Level \(player.level) · \(LevelSystem.title(forLevel: player.level))")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
            Label(player.isReady ? "Ready" : "Not ready",
                  systemImage: player.isReady ? "checkmark.circle.fill" : "clock")
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(player.isReady ? Color.ma.textCorrect : Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .background(isCurrentUser ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

#Preview("Room components") {
    ScrollView {
        VStack(spacing: MASpacing.md) {
            RoomCard(room: SeedData.rooms[0])
            LobbyPlayerRow(player: SeedData.roomRegulars[0])
            LobbyPlayerRow(player: RoomPlayer(id: "alex", nickname: "Alex Morgan", level: 7),
                           isCurrentUser: true)
            InfoNote(text: "Private room? Ask your host for an invite code.")
        }
        .padding()
    }
    .maScreenBackground()
}
