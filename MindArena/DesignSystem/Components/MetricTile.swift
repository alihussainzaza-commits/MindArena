//
//  MetricTile.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// A big number with a label under it, used on the profile and dashboards.
struct MetricTile: View {
    let value: String
    let label: String
    var icon: String?
    // Set for numbers that count up after a game.
    private var count: Int?
    private var sign = ""
    @ReducedMotion private var reduceMotion
    @State private var hasCounted = false

    init(value: String, label: String, icon: String? = nil) {
        self.value = value
        self.label = label
        self.icon = icon
    }

    init(count: Int, sign: String = "", label: String, icon: String? = nil) {
        self.init(value: sign + count.formatted(), label: label, icon: icon)
        self.count = count
        self.sign = sign
    }

    var body: some View {
        VStack(spacing: 2) {
            if let icon {
                // Symbols have different heights. One line of text keeps the numbers next to each other level.
                Text(verbatim: " ")
                    .overlay { Image(systemName: icon).fixedSize() }
                    .font(.headline)
                    .foregroundStyle(Color.ma.textAccent)
            }
            number
                .font(MAFont.stat)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
                .multilineTextAlignment(.center)
        }
        // From the top, so a label with two lines doesn't move its number up.
        .frame(maxWidth: .infinity, minHeight: 77, maxHeight: .infinity, alignment: .top)
        .padding(MASpacing.md)
        .cardSurface(Color.ma.bgSurface, radius: MARadius.md)
        // Read the whole tile as one item for VoiceOver.
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
        .onAppear {
            withAnimation(.easeOut(duration: 0.9).delay(0.2)) { hasCounted = true }
        }
    }

    @ViewBuilder
    private var number: some View {
        if let count, !reduceMotion {
            CountingText(value: hasCounted ? Double(count) : 0, sign: sign)
        } else {
            Text(value)
        }
    }
}

// Shows every number on the way to the last one.
struct CountingText: View, Animatable {
    var value: Double
    var sign = ""

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        Text(sign + Int(value.rounded()).formatted())
    }
}

#Preview {
    HStack(spacing: MASpacing.md) {
        MetricTile(value: "7", label: "Level", icon: "star")
        MetricTile(value: "#12", label: "Weekly rank", icon: "chart.bar")
        MetricTile(value: "2,460", label: "XP", icon: "bolt")
    }
    .padding()
    .maScreenBackground()
}
