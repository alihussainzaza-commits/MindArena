//
//  ListRow.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Row with a coloured icon, a title, some detail text and a chevron.
struct ListRow: View {
    let title: String
    var detail: String?
    var icon: String = "square.grid.2x2"
    var tint: Color = Color.ma.primary
    var trailing: String = "Browse"

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(width: MASize.iconTile, height: MASize.iconTile)
                .background(tint)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                if let detail {
                    Text(detail)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            Spacer()
            Text(trailing)
                .font(MAFont.caption.weight(.medium))
                .foregroundStyle(Color.ma.textLink)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}
