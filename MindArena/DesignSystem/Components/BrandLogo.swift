//
//  BrandLogo.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// App logo shown on the welcome, login and splash screens.
struct BrandLogo: View {
    var size: CGFloat = 96

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(Color.ma.primary)
            Image(systemName: "brain.head.profile")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundStyle(Color.ma.textOnPrimary)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("MindArena logo")
    }
}

// The app name and tagline, shown under the logo.
struct BrandWordmark: View {
    var showTagline: Bool = true

    var body: some View {
        VStack(spacing: MASpacing.xs) {
            Text("MindArena")
                .font(MAFont.wordmark())
                .foregroundStyle(Color.ma.textPrimary)
            if showTagline {
                Text("Think. Play. Rise.")
                    .font(MAFont.body)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    VStack(spacing: MASpacing.lg) {
        BrandLogo()
        BrandWordmark()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .maScreenBackground()
}
