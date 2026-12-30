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
    // The same character as on the card that opened the page.
    var character: CharacterKind?
    // Things that belong in the header, like tabs or a character.
    @ViewBuilder var extra: () -> Extra

    @Environment(\.dynamicTypeSize) private var typeSize

    // Very large text needs the whole width.
    private var shownCharacter: CharacterKind? { typeSize.isAccessibilitySize ? nil : character }

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            HStack(alignment: .center) {
                titles
                if let shownCharacter {
                    Spacer(minLength: MASpacing.sm)
                    CharacterView(kind: shownCharacter, size: 88)
                        .headerCharacter()
                        .padding(.trailing, MASpacing.xs)
                }
            }
            extra()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .headerBlock(character: shownCharacter)
    }

    private var titles: some View {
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
        }
        .modifier(AppearsAfterColor())
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension ScreenHeader where Extra == EmptyView {
    init(contextLabel: String? = nil, title: String, subtitle: String? = nil, character: CharacterKind? = nil) {
        self.init(contextLabel: contextLabel, title: title, subtitle: subtitle, character: character) { EmptyView() }
    }
}

// The title comes in when the card's colour has left, so it's always easy to read.
private struct AppearsAfterColor: ViewModifier {
    @Environment(\.opensFromCard) private var opensFromCard
    @Environment(\.isGoingBackToCard) private var isGoingBack
    @State private var isVisible = false

    func body(content: Content) -> some View {
        content
            // Going back, the card brings its own title.
            .opacity(!opensFromCard || (isVisible && !isGoingBack) ? 1 : 0)
            .onAppear {
                withAnimation(.easeOut(duration: 0.2).delay(0.3)) { isVisible = true }
            }
    }
}

#Preview {
    ScreenHeader(contextLabel: "Player · Alex Morgan",
                 title: "What will you play?",
                 subtitle: "Pick a mode or a category.")
        .padding()
        .maScreenBackground()
}
