//
//  ScreenHeader.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Small uppercase label with a big title underneath. Sits at the top of a screen.
struct ScreenHeader: View {
    let contextLabel: String
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            Text(contextLabel)
                .font(MAFont.contextLabel)
                .textCase(.uppercase)
                .foregroundStyle(Color.ma.textMuted)
                .accessibilityAddTraits(.isHeader)
            Text(title)
                .font(MAFont.pageTitle)
                .foregroundStyle(Color.ma.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(MAFont.body)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    ScreenHeader(contextLabel: "Player · Alex Morgan",
                 title: "What will you play?",
                 subtitle: "Pick a mode or a category.")
        .padding()
        .maScreenBackground()
}
