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
    static var pageTitle: Font { .system(.title, design: .rounded).weight(.heavy) }

    // Big numbers like scores and XP (use .monospacedDigit() with this).
    static var stat: Font { .system(.title2, design: .rounded).weight(.heavy) }

    // Heading above a group of content.
    static var section: Font { .system(.headline, design: .rounded).weight(.bold) }

    // Title inside a list row or card.
    static var rowTitle: Font { .system(.subheadline, design: .rounded).weight(.bold) }

    // Normal body text and descriptions.
    static var body: Font { .system(.subheadline, design: .rounded) }

    // Small supporting text.
    static var caption: Font { .system(.footnote, design: .rounded) }

    // Small uppercase label, e.g. "PLAYER · ALEX MORGAN".
    static var contextLabel: Font { .system(.caption2, design: .rounded).weight(.semibold) }
}
