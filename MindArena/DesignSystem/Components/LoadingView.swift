//
//  LoadingView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// Shown while a page loads. After 1 second Atlas comes and his antenna blinks.
struct LoadingView: View {
    var text = "Loading…"
    @ReducedMotion private var reduceMotion
    @State private var isSlow = false

    var body: some View {
        VStack(spacing: MASpacing.sm) {
            if isSlow {
                AtlasFigure(pose: AtlasPose(face: .thinking), size: 96, antennaBlinks: !reduceMotion)
                    .transition(.opacity)
                    .accessibilityHidden(true)
            } else {
                ProgressView()
                    .frame(height: 96)
            }
            Text(text)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, MASpacing.lg)
        .task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            withFade { isSlow = true }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    LoadingView().maScreenBackground()
}
