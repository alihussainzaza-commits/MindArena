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

    var body: some View {
        VStack(spacing: 2) {
            if let icon {
                Image(systemName: icon)
                    .font(.headline)
                    .foregroundStyle(Color.ma.textAccent)
            }
            Text(value)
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
        .frame(maxWidth: .infinity, minHeight: 77, maxHeight: .infinity)
        .padding(MASpacing.md)
        .cardSurface(Color.ma.bgSurface, radius: MARadius.md)
        // Read the whole tile as one item for VoiceOver.
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(value) \(label)")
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
