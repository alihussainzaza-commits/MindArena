//
//  Spacing.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Spacing values we reuse so padding stays consistent everywhere.
enum MASpacing {
    // Left/right padding on a screen.
    static let page: CGFloat = 22
    static let card: CGFloat = 16

    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24

    // Stops content from stretching too wide on iPad.
    static let readableWidth: CGFloat = 700
}

// Corner radius values.
enum MARadius {
    static let sm: CGFloat = 12
    static let md: CGFloat = 22
    static let lg: CGFloat = 24
    static let hero: CGFloat = 26
    static let tile: CGFloat = 14
    static let full: CGFloat = 999
}

// Standard heights for buttons, inputs and icon tiles.
enum MASize {
    // The solid edge under cards and buttons.
    static let edge: CGFloat = 4
    static let button: CGFloat = 46
    static let buttonLarge: CGFloat = 54
    static let input: CGFloat = 48
    static let iconTile: CGFloat = 40
    // Minimum size for anything tappable.
    static let hitTarget: CGFloat = 44
}
