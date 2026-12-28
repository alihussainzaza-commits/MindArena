//
//  AtlasPropView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// What Atlas holds or what floats around him, in the same 200 x 230 space.
struct AtlasPropView: View {
    let prop: AtlasProp

    var body: some View {
        switch prop {
        case .none:
            EmptyView()
        case .sleep:
            FloatingSymbols(symbols: ["z", "z", "z"]).offset(x: 74, y: -78)
        case .juggle:
            JuggleView().offset(y: -70)
        case .magnifier:
            Image(systemName: "magnifyingglass")
                .font(.system(size: 62, weight: .heavy))
                .foregroundStyle(Color.ma.general)
                .offset(x: 78, y: 0)
        case .stars:
            CirclingStars().offset(y: -104)
        case .confetti:
            ConfettiBurst().frame(width: 300, height: 260)
        case .cable, .cablePluggedIn:
            CableView(isPluggedIn: prop == .cablePluggedIn).offset(y: 82)
        }
    }
}

// Small letters that float up while he sleeps.
private struct FloatingSymbols: View {
    let symbols: [String]
    @State private var isUp = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(symbols.indices, id: \.self) { index in
                Text(symbols[index])
                    .font(.system(size: 24 + CGFloat(index) * 9, weight: .black, design: .rounded))
                    .foregroundStyle(Color.ma.accent)
                    .offset(y: isUp ? -CGFloat(index) * 14 : 0)
                    .opacity(isUp ? 1 : 0.3)
            }
        }
        .onAppear {
            // Two moves and then it's still, so a sleeping Atlas uses no battery.
            withAnimation(.easeInOut(duration: 1.4).repeatCount(3, autoreverses: true)) { isUp = true }
        }
    }
}

// Three category colours going round in a circle.
private struct JuggleView: View {
    @State private var angle = 0.0

    var body: some View {
        ZStack {
            ForEach(0..<3) { index in
                let kind: CharacterKind = [.puzzle, .bulb, .globe][index]
                CharacterView(kind: kind, size: 46)
                    .rotationEffect(.degrees(-angle))
                    .offset(y: -66)
                    .rotationEffect(.degrees(angle + Double(index) * 120))
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 2.4)) { angle = 720 }
        }
    }
}

private struct CirclingStars: View {
    @State private var angle = 0.0

    var body: some View {
        ZStack {
            ForEach(0..<4) { index in
                Image(systemName: "star.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Color.ma.general)
                    .offset(x: 48)
                    .rotationEffect(.degrees(angle + Double(index) * 90))
            }
        }
        .onAppear {
            withAnimation(.linear(duration: 1.8)) { angle = 720 }
        }
    }
}

// The plug and the socket. They meet when the connection is back.
private struct CableView: View {
    let isPluggedIn: Bool

    var body: some View {
        HStack(spacing: isPluggedIn ? -4 : 40) {
            Image(systemName: "powerplug.fill")
                .rotationEffect(.degrees(90))
            Image(systemName: "poweroutlet.type.g.fill")
        }
        .font(.system(size: 44, weight: .bold))
        .foregroundStyle(isPluggedIn ? Color.ma.correct : Color.ma.general)
    }
}

// Paper pieces that fall once.
struct ConfettiBurst: View {
    @State private var hasFallen = false
    private let colors = [Color.ma.reasoning, Color.ma.memory, Color.ma.creativity, Color.ma.language, Color.ma.general, Color.ma.accent]

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<28, id: \.self) { index in
                // Spread by the number, so every piece has its own place without random values.
                let x = Double((index * 37) % 100) / 100
                let turn = Double((index * 53) % 360)
                RoundedRectangle(cornerRadius: index.isMultiple(of: 3) ? 5 : 2)
                    .fill(colors[index % colors.count])
                    .frame(width: 9, height: index.isMultiple(of: 3) ? 9 : 13)
                    .rotationEffect(.degrees(hasFallen ? turn + 300 : turn))
                    .position(x: geo.size.width * x,
                              y: hasFallen ? geo.size.height * (0.2 + Double((index * 29) % 80) / 100) : -20)
                    .opacity(hasFallen ? 0 : 1)
                    .animation(.easeOut(duration: 1.6 + Double(index % 5) * 0.25), value: hasFallen)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { hasFallen = true }
    }
}
