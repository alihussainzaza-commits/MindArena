//
//  SplashView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Launch screen with the logo and app name, shown while the app starts up.
struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    var body: some View {
        VStack(spacing: MASpacing.lg) {
            BrandLogo(size: 112)
                .scaleEffect(appeared || reduceMotion ? 1 : 0.85)
                .opacity(appeared || reduceMotion ? 1 : 0)
            BrandWordmark()
                .opacity(appeared || reduceMotion ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .maScreenBackground()
        .onAppear {
            // Skip the fade-in if the user has reduce motion turned on.
            guard !reduceMotion else { return }
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
        }
    }
}

#Preview {
    SplashView()
}
