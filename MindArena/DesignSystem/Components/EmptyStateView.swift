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

    var body: some View {
        VStack(spacing: MASpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 40))
                .foregroundStyle(Color.ma.textMuted)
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
