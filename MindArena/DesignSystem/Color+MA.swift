//
//  Color+MA.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI
import UIKit

extension Color {
    // App palette, used like Color.ma.primary so we never hard-code colours in views.
    static let ma = MAPalette()
}

// All the named colours for the app. Every colour has a light and a dark value
// so the app works in both appearances.
struct MAPalette {
    // Backgrounds
    let bgBase      = Color(light: 0xFFF6E6, dark: 0x0C1F1D)
    let bgSurface   = Color(light: 0xFFFFFF, dark: 0x15332F)
    let bgHighlight = Color(light: 0xF3EAD8, dark: 0x1E4540)
    let bgSelected  = Color(light: 0xE3EFEA, dark: 0x24504A)
    let bgDisabled  = Color(light: 0xECE6DA, dark: 0x1A3632)

    // Brand
    let primary   = Color(light: 0xE8552A, dark: 0xFF6A3D)
    let accent    = Color(light: 0xD9F45B, dark: 0xD9F45B)

    // Text
    let textPrimary   = Color(light: 0x0C1F1D, dark: 0xFFF6E6)
    let textMuted     = Color(light: 0x4A6560, dark: 0xA9C4BD)
    let textOnPrimary = Color(light: 0x1F0C04, dark: 0x1F0C04)
    let textLink      = Color(light: 0x4F6E00, dark: 0xD9F45B)
    let textError     = Color(light: 0xC02020, dark: 0xFF9E96)
    let textWarning   = Color(light: 0x8A5200, dark: 0xFFB020)
    // Text and small icons for right answers and "saved" messages.
    let textCorrect   = Color(light: 0x17703A, dark: 0x4ADE80)
    // Icons and bars that are lime in dark mode. Lime can't be seen on a light background.
    let highlight     = Color(light: 0x4F6E00, dark: 0xD9F45B)

    // Borders
    let borderInk  = Color(light: 0xD6CDBB, dark: 0x2E5E57)
    let borderSoft = Color(light: 0xE6DED0, dark: 0x24504A)

    // Right / wrong answer feedback
    let correct = Color(light: 0x1E8E4A, dark: 0x4ADE80)
    let wrong   = Color(light: 0xD23C3C, dark: 0xFF6B6B)

    // One colour per category
    let reasoning  = Color(light: 0x2F6FD6, dark: 0x6EA8FF)
    let memory     = Color(light: 0x7B4FD1, dark: 0xC59BFF)
    let creativity = Color(light: 0xD14A78, dark: 0xFF8FB1)
    let language   = Color(light: 0x13917C, dark: 0x5FE0C8)
    let general    = Color(light: 0xB07A00, dark: 0xFFC857)
}

extension Color {
    // Picks the dark value in dark mode and the light value otherwise.
    init(light: UInt, dark: UInt) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(rgb: dark)
                : UIColor(rgb: light)
        })
    }
}

private extension UIColor {
    // Builds a colour from a hex value like 0xFF6A3D.
    convenience init(rgb: UInt) {
        self.init(
            red:   CGFloat((rgb >> 16) & 0xFF) / 255.0,
            green: CGFloat((rgb >> 8) & 0xFF) / 255.0,
            blue:  CGFloat(rgb & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}
