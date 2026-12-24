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
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            if let icon {
                Image(systemName: icon)
                    .foregroundStyle(Color.ma.highlight)
            }
            Text(value)
                .font(MAFont.stat)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textPrimary)
            Text(label)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .frame(maxWidth: .infinity, minHeight: 77, alignment: .leading)
        .padding(MASpacing.md)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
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
