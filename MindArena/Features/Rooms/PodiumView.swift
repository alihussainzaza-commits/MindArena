//
//  PodiumView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The top 3 on blocks. They rise from the 3rd to the 1st place and then the crown lands.
// Works with 1 or 2 players too.
struct PodiumView: View {
    let standings: [MatchStanding]
    var myColor: Color = Color.ma.primary

    @ReducedMotion private var reduceMotion
    @State private var hasRisen = false
    @State private var hasCrown = false

    // 2nd, 1st, 3rd from left to right.
    private var order: [MatchStanding] {
        let top = Array(standings.prefix(3))
        switch top.count {
        case 3: return [top[1], top[0], top[2]]
        case 2: return [top[1], top[0]]
        default: return top
        }
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: MASpacing.sm) {
            ForEach(order) { standing in
                // Players who share a place stand on blocks of the same height.
                place(standing, rank: standing.place - 1)
            }
        }
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity)
        .onAppear {
            hasRisen = true
            guard !reduceMotion else {
                hasCrown = true
                return
            }
            withAnimation(.spring(duration: 0.45, bounce: 0.5).delay(0.95)) { hasCrown = true }
        }
    }

    private func place(_ standing: MatchStanding, rank: Int) -> some View {
        let height: CGFloat = [118, 76, 52][min(rank, 2)]
        let isUp = hasRisen || reduceMotion
        return VStack(spacing: 0) {
            Text(standing.isCurrentUser ? "\(standing.name) (you)" : standing.name)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
            Text("\(standing.points.formatted()) points")
                .font(MAFont.caption)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textMuted)
            PlayerBlob(color: standing.isCurrentUser ? myColor : PlayerBlob.color(for: standing.id),
                       size: rank == 0 ? 66 : 52, height: rank == 0 ? 60 : 46, isOpen: rank == 0)
                .overlay(alignment: .top) {
                    // No crown for a game without points.
                    if rank == 0 && standing.points > 0 {
                        CrownShape().fill(Color.ma.accent)
                            .frame(width: 46, height: 26)
                            .offset(y: hasCrown ? -20 : -90)
                            .opacity(hasCrown ? 1 : 0)
                    }
                }
                .padding(.top, rank == 0 ? 26 : MASpacing.sm)
            UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18, style: .continuous)
                .fill(rank == 0 ? Color.ma.primary : Color.ma.bgHighlight)
                .frame(height: isUp ? height : 0)
                .overlay {
                    Text("\(standing.place)")
                        .font(.system(rank == 0 ? .largeTitle : .title, design: .rounded).weight(.heavy))
                        .foregroundStyle(rank == 0 ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                        .opacity(isUp ? 1 : 0)
                }
        }
        .frame(maxWidth: 170)
        .motion(.spring(duration: 0.5, bounce: 0.25).delay(Double(2 - min(rank, 2)) * 0.22), value: hasRisen)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Place \(standing.place), \(standing.name)\(standing.isCurrentUser ? ", you" : ""), \(standing.points) points")
    }
}

// The top of the results page: the title and the podium.
struct ResultsHeader: View {
    let title: String
    let subtitle: String
    let standings: [MatchStanding]
    var myColor: Color = Color.ma.primary

    var body: some View {
        VStack(spacing: MASpacing.xs) {
            Text(title)
                .font(MAFont.pageTitle)
                .foregroundStyle(Color.ma.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textMuted)
            if !standings.isEmpty {
                PodiumView(standings: standings, myColor: myColor)
                    .padding(.top, MASpacing.md)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .headerBlock(bottomPadding: standings.isEmpty ? MASpacing.lg : 0)
    }
}

// Everyone after the 3rd place.
struct OtherPlaces: View {
    let standings: [MatchStanding]

    var body: some View {
        if standings.count > 3 {
            VStack(spacing: MASpacing.sm) {
                ForEach(standings.dropFirst(3)) { StandingRow(standing: $0) }
            }
        }
    }
}

// Atlas with a few kind words after a game.
struct AtlasNote: View {
    let outcome: GameOutcome
    var isActive = true
    var title: String?
    let text: String

    var body: some View {
        HStack(alignment: .bottom, spacing: MASpacing.sm) {
            AtlasReaction(outcome: outcome, size: 92, isActive: isActive)
            VStack(alignment: .leading, spacing: 2) {
                if let title {
                    Text(title).font(MAFont.section)
                }
                Text(text)
                    .font(MAFont.caption)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(Color.ma.textPrimary)
            .padding(MASpacing.card)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.ma.bgHighlight, in: UnevenRoundedRectangle(topLeadingRadius: 22, bottomLeadingRadius: 6, bottomTrailingRadius: 22, topTrailingRadius: 22, style: .continuous))
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Results · dark") {
    ScrollView {
        VStack(spacing: MASpacing.xl) {
            ResultsHeader(title: "Results", subtitle: "Mind Sprint", standings: (1...5).map {
                MatchStanding(id: "p\($0)", place: $0, name: "Player \($0)", points: 900 - $0 * 100, isCurrentUser: $0 == 2)
            })
            AtlasNote(outcome: .lost, title: "So close!", text: "Practise Reasoning against Atlas.")
        }
        .padding(.horizontal, MASpacing.page)
    }
    .maScreenBackground()
    .preferredColorScheme(.dark)
}

#Preview("Draw · light") {
    ScrollView {
        VStack(spacing: MASpacing.xl) {
            ResultsHeader(title: "It's a draw!", subtitle: "Mind Sprint", standings: [
                MatchStanding(id: "a", place: 1, name: "Alex", points: 740, isCurrentUser: true),
                MatchStanding(id: "b", place: 1, name: "Sam", points: 740),
                MatchStanding(id: "c", place: 3, name: "Jo", points: 300)
            ])
            AtlasNote(outcome: .draw, title: "Well matched!", text: "Try a harder quiz next time.")
        }
        .padding(.horizontal, MASpacing.page)
    }
    .maScreenBackground()
    .overlay { ResultEffect(outcome: .draw) }
    .preferredColorScheme(.light)
}
