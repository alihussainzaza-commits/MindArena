//
//  Typography.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Fonts used around the app. We stick to the system font with Dynamic Type
// text styles so everything scales with the user's text size setting.
enum MAFont {
    // The big "MindArena" title on the welcome and login screens.
    static func wordmark() -> Font {
        .system(size: 42, weight: .heavy, design: .rounded)
    }

    // Main screen title, e.g. "What will you play?".
    static var pageTitle: Font { .title.weight(.semibold) }

    // Big numbers like scores and XP (use .monospacedDigit() with this).
    static var stat: Font { .title2.weight(.semibold) }

    // Heading above a group of content.
    static var section: Font { .headline }

    // Title inside a list row or card.
    static var rowTitle: Font { .subheadline.weight(.medium) }

    // Normal body text and descriptions.
    static var body: Font { .subheadline }

    // Small supporting text.
    static var caption: Font { .footnote }

    // Small uppercase label, e.g. "PLAYER · ALEX MORGAN".
    static var contextLabel: Font { .caption2.weight(.semibold) }
}
