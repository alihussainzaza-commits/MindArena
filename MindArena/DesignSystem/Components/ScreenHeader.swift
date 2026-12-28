//
//  ScreenHeader.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Small uppercase label with a big title underneath. Sits at the top of a screen.
struct ScreenHeader<Extra: View>: View {
    var contextLabel: String?
    let title: String
    var subtitle: String?
    // Things that belong in the header, like tabs or a character.
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            if let contextLabel {
                Text(contextLabel)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Text(title)
                .font(MAFont.pageTitle)
                .foregroundStyle(Color.ma.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(MAFont.body)
                    .foregroundStyle(Color.ma.textMuted)
            }
            extra()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .headerBlock()
    }
}

extension ScreenHeader where Extra == EmptyView {
    init(contextLabel: String? = nil, title: String, subtitle: String? = nil) {
        self.init(contextLabel: contextLabel, title: title, subtitle: subtitle) { EmptyView() }
    }
}

#Preview {
    ScreenHeader(contextLabel: "Player · Alex Morgan",
                 title: "What will you play?",
                 subtitle: "Pick a mode or a category.")
        .padding()
        .maScreenBackground()
}
