//
//  NewPlayerWelcomeView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// Atlas welcomes someone who just made an account. Shown once, before Play home.
struct NewPlayerWelcomeView: View {
    let name: String
    let onStart: () -> Void
    @State private var step = 0

    var body: some View {
        ScrollView {
            VStack(spacing: MASpacing.xl) {
                AtlasActor(act: step == 0 ? .hello(name) : .celebrate, actID: step + 1, size: 210, showsBubble: false) {
                    if step == 0 { step = 1 }
                }
                .padding(.top, 70)

                VStack(spacing: MASpacing.sm) {
                    Text("Welcome, \(name)!")
                        .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                        .foregroundStyle(Color.ma.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text("I'm Atlas. Let's play and learn together!")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textMuted)
                }
                .multilineTextAlignment(.center)

                PrimaryButton("Let's play", icon: "play.fill", action: onStart)
            }
            .padding(MASpacing.page)
            .maReadableWidth()
        }
        .scrollBounceBehavior(.basedOnSize)
        .maScreenBackground()
        .overlay { ResultEffect(outcome: .won) }
    }
}

#Preview("New player · light") {
    NewPlayerWelcomeView(name: "Sara") {}
        .preferredColorScheme(.light)
}
