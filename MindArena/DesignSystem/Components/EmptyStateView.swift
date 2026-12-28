//
//  EmptyStateView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Centered message for when there's nothing to show yet.
struct EmptyStateView: View {
    let icon: String
    let title: String
    var message: String?
    // Off when a page has more than one empty list, so only one Atlas moves.
    var showsAtlas = true

    private var isOffline: Bool { icon.hasPrefix("wifi") }

    var body: some View {
        VStack(spacing: MASpacing.md) {
            if showsAtlas {
                // He looks for something, or holds the cable when there's no connection.
                AtlasActor(act: isOffline ? .offline : .nothingFound, actID: 1, size: 110, showsBubble: false)
                    .accessibilityHidden(true)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 34))
                    .foregroundStyle(Color.ma.textMuted)
            }
            Text(title)
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
            if let message {
                Text(message)
                    .font(MAFont.body)
                    .foregroundStyle(Color.ma.textMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(MASpacing.xl)
    }
}
