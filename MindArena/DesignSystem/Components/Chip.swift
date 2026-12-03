//
//  Chip.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Small rounded tag like "Live rooms".
struct Chip: View {
    let title: String
    var icon: String?

    var body: some View {
        HStack(spacing: MASpacing.xs) {
            if let icon {
                Image(systemName: icon)
            }
            Text(title)
        }
        .font(MAFont.caption.weight(.medium))
        .foregroundStyle(Color.ma.textPrimary)
        .padding(.horizontal, MASpacing.md)
        .padding(.vertical, MASpacing.sm)
        .background(Color.ma.bgSurface)
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.ma.borderInk, lineWidth: 1))
    }
}
