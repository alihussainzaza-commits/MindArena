//
//  CardView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Rounded card with a border, used to group content.
struct CardView<Content: View>: View {
    var fill: Color = Color.ma.bgHighlight
    var cornerRadius: CGFloat = MARadius.lg
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(MASpacing.card)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.ma.borderInk, lineWidth: 1)
            )
    }
}

#Preview {
    CardView {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            Text("Level 7 · Curious Challenger")
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text("2,460 XP • 540 XP to Level 8")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
    }
    .padding()
    .maScreenBackground()
}
