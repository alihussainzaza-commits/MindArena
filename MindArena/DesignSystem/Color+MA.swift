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
    // Backgrounds, from the one the user picked in the settings
    let bgBase      = Color(themed: \.base)
    let bgSurface   = Color(themed: \.surface)
    let bgHighlight = Color(themed: \.highlight)
    let bgSelected  = Color(themed: \.selected)
    let bgDisabled  = Color(themed: \.disabled)
    // The solid line under cards, and the coloured level header.
    let edge        = Color(themed: \.edge)
    let levelHeader = Color(themed: \.header)

    // Brand
    let primary     = Color(light: 0xFF6A3D, dark: 0xFF6A3D)
    let primaryEdge = Color(light: 0xC9461D, dark: 0xC9461D)
    // Behind something that is chosen, like an answer.
    let primaryTint = Color(light: 0xFFE6DC, dark: 0x4A2B22)
    // The soft circle in the page headers.
    let headerGlow  = Color(light: 0xFFE6DC, darkShade: \.highlight)
    let accent    = Color(light: 0xD9F45B, dark: 0xD9F45B)

    // Text
    let textPrimary   = Color(light: 0x0C1F1D, dark: 0xF7F4EC)
    let textMuted     = Color(light: 0x4A6560, dark: 0xAEB8CA)
    let textOnPrimary = Color(light: 0x0C1F1D, dark: 0x0C1F1D)
    // On the level header, which is always dark.
    let textOnHeader  = Color(light: 0xF7F4EC, dark: 0xF7F4EC)
    // Orange is too light to read on white, so text uses a darker one.
    let textAccent    = Color(light: 0xA8340F, dark: 0xFF9A78)
    let textLink      = Color(light: 0x4F6E00, dark: 0xD9F45B)
    let textError     = Color(light: 0xC02020, dark: 0xFF9E96)
    let textWarning   = Color(light: 0x8A5200, dark: 0xFFB020)
    // Text and small icons for right answers and "saved" messages.
    let textCorrect   = Color(light: 0x17703A, dark: 0x6BE39A)
    // Icons and bars that are lime in dark mode. Lime can't be seen on a light background.
    let highlight     = Color(light: 0x4F6E00, dark: 0xD9F45B)

    // Borders
    let borderInk  = Color(themed: \.border)
    let borderSoft = Color(themed: \.softBorder)

    // Right / wrong answer feedback
    let correct = Color(light: 0x6BE39A, dark: 0x6BE39A)
    let wrong   = Color(light: 0xFF7D76, dark: 0xFF7D76)
    let correctEdge = Color(light: 0x2F9E5C, dark: 0x2F9E5C)
    let wrongEdge   = Color(light: 0xC23B3B, dark: 0xC23B3B)
    let correctTint = Color(light: 0xDDF7E6, dark: 0x1E3D2C)
    let wrongTint   = Color(light: 0xFFE3E1, dark: 0x4A2529)
    let warningTint = Color(light: 0xFFEDC9, dark: 0x40331A)
    // The characters.
    let cream     = Color(light: 0xFFF6E6, dark: 0xFFF6E6)
    let creamEdge = Color(light: 0xF2D3BE, dark: 0xF2D3BE)
    // Atlas. His eyes, mouth and antenna ball are the accent colour.
    let atlasHead     = Color(light: 0xFF6A3D, dark: 0xFF6A3D)
    // Also his body and arms.
    let atlasEdge     = Color(light: 0xC9461D, dark: 0xC9461D)
    let atlasEar      = Color(light: 0xFFC857, dark: 0xFFC857)
    let atlasEarEdge  = Color(light: 0xD29A22, dark: 0xD29A22)
    let atlasStick    = Color(light: 0x0C1F1D, dark: 0xAEB8CA)
    let atlasStickOnDark = Color(light: 0xAEB8CA, dark: 0xAEB8CA)
    // The loading screen is the same in every theme.
    let splashGlow    = Color(light: 0xFFE6DC, dark: 0xFFE6DC)
    let cardBack  = Color(light: 0x7B4FD1, dark: 0x7B4FD1)
    // Crowns and stars.
    let gold = Color(light: 0xB07A00, dark: 0xFFC857)

    // Badges: the medal, the line under it, and the card behind.
    let bronze     = Color(light: 0xD98E4F, dark: 0xD98E4F)
    let bronzeEdge = Color(light: 0x9A5B26, dark: 0x9A5B26)
    let bronzeTint = Color(light: 0xFBE9DA, dark: 0x3D2A1C)
    let silver     = Color(light: 0xBCC6D1, dark: 0xC9D2DC)
    let silverEdge = Color(light: 0x7F8B98, dark: 0x7F8B98)
    let silverTint = Color(light: 0xEBEFF4, dark: 0x333B45)
    let medalGold  = Color(light: 0xFFC933, dark: 0xFFC933)
    let goldEdge   = Color(light: 0xB88300, dark: 0xB88300)
    let goldTint   = Color(light: 0xFFF1C7, dark: 0x443714)

    // One colour per category, only for card corners and icons.
    let reasoning  = Color(light: 0x6EA8FF, dark: 0x6EA8FF)
    let memory     = Color(light: 0xC59BFF, dark: 0xC59BFF)
    let creativity = Color(light: 0xFF8FB1, dark: 0xFF8FB1)
    let language   = Color(light: 0x5FE0C8, dark: 0x5FE0C8)
    let general    = Color(light: 0xFFC857, dark: 0xFFC857)
}

extension Color {
    // A shade of the chosen background, for light or dark mode.
    init(themed shade: KeyPath<AppBackground.Shades, UInt>) {
        self.init(uiColor: UIColor { traits in
            let background = traits.appBackground
            let shades = traits.userInterfaceStyle == .dark ? background.dark : background.light
            return UIColor(rgb: shades[keyPath: shade])
        })
    }

    // One fixed colour for light mode, and a shade of the background for dark mode.
    init(light: UInt, darkShade: KeyPath<AppBackground.Shades, UInt>) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(rgb: traits.appBackground.dark[keyPath: darkShade])
                                               : UIColor(rgb: light)
        })
    }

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

extension BadgeTier {
    var color: Color {
        switch self {
        case .bronze: Color.ma.bronze
        case .silver: Color.ma.silver
        case .gold: Color.ma.medalGold
        }
    }

    var edge: Color {
        switch self {
        case .bronze: Color.ma.bronzeEdge
        case .silver: Color.ma.silverEdge
        case .gold: Color.ma.goldEdge
        }
    }

    var tint: Color {
        switch self {
        case .bronze: Color.ma.bronzeTint
        case .silver: Color.ma.silverTint
        case .gold: Color.ma.goldTint
        }
    }
}

extension CategoryToken {
    // The category's colour when it's used for text.
    var textColor: Color {
        switch self {
        case .reasoning: Color(light: 0x1F55B0, dark: 0x8FBCFF)
        case .memory: Color(light: 0x6538B8, dark: 0xD0AEFF)
        case .creativity: Color(light: 0xA3265A, dark: 0xFF9FBC)
        case .language: Color(light: 0x0B6656, dark: 0x5FE0C8)
        case .general: Color(light: 0x7A5200, dark: 0xFFC857)
        }
    }
}
