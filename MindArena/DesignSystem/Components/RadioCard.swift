//
//  RadioCard.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Tappable card with a radio button, used for choosing a role or difficulty.
struct RadioCard: View {
    let title: String
    let subtitle: String
    var icon: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MASpacing.md) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                        .frame(width: MASize.iconTile, height: MASize.iconTile)
                        .background(isSelected ? Color.ma.primary : Color.ma.bgSelected)
                        .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text(subtitle)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? Color.ma.primary : Color.ma.textMuted)
            }
            .padding(MASpacing.md)
            .background(Color.ma.bgSurface)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                    .stroke(isSelected ? Color.ma.primary : Color.ma.borderInk,
                            lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}
