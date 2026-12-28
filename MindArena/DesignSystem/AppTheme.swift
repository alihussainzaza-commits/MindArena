//
//  AppTheme.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import SwiftUI
import UIKit

// Light or dark, or whatever iOS is set to.
enum AppAppearance: String, CaseIterable, Identifiable {
    case system = "System", light = "Light", dark = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

// The background colours the user can pick. Text and button colours stay
// the same, so every background has to keep them readable (there's a test for it).
enum AppBackground: Int, CaseIterable, Identifiable {
    case standard, green, ocean, violet, rose, plain

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .standard: "Default"
        case .green: "Green"
        case .ocean: "Ocean"
        case .violet: "Violet"
        case .rose: "Rose"
        case .plain: "Black & white"
        }
    }

    // The level that unlocks it. Default and Black & white are for everyone,
    // because some people need them to read well.
    var reward: LevelReward? {
        switch self {
        case .standard, .plain: nil
        case .green: .rookie
        case .ocean: .curiousChallenger
        case .violet, .rose: .grandTactician
        }
    }

    func isUnlocked(for user: AppUser?) -> Bool {
        guard let reward, let user else { return true }
        return user.has(reward)
    }

    // One set for light mode and one for dark mode.
    struct Shades {
        let base, surface, highlight, selected, disabled, border, softBorder: UInt
    }

    var light: Shades {
        switch self {
        case .standard: Shades(base: 0xFFF6E6, surface: 0xFFFFFF, highlight: 0xF3EAD8, selected: 0xE3EFEA, disabled: 0xECE6DA, border: 0xD6CDBB, softBorder: 0xE6DED0)
        case .green: Shades(base: 0xEAF6EC, surface: 0xFFFFFF, highlight: 0xDDEFE0, selected: 0xD9EFE0, disabled: 0xE0E9E1, border: 0xB9D1BF, softBorder: 0xD0E2D4)
        case .ocean: Shades(base: 0xEAF3FC, surface: 0xFFFFFF, highlight: 0xDCE9F7, selected: 0xD9E9F8, disabled: 0xE1E8F0, border: 0xB9CDE2, softBorder: 0xD0DEEC)
        case .violet: Shades(base: 0xF4F0FC, surface: 0xFFFFFF, highlight: 0xEAE4F7, selected: 0xE8E2F8, disabled: 0xE9E5EF, border: 0xCFC4E4, softBorder: 0xE0D8EE)
        case .rose: Shades(base: 0xFDF0F3, surface: 0xFFFFFF, highlight: 0xF8E4E9, selected: 0xF8E3E9, disabled: 0xEFE5E8, border: 0xE2C3CB, softBorder: 0xEEDADF)
        case .plain: Shades(base: 0xF6F6F8, surface: 0xFFFFFF, highlight: 0xEBEBEF, selected: 0xE7ECEE, disabled: 0xE8E8EC, border: 0xCDCDD4, softBorder: 0xDFDFE4)
        }
    }

    var dark: Shades {
        switch self {
        case .standard: Shades(base: 0x0C1F1D, surface: 0x15332F, highlight: 0x1E4540, selected: 0x24504A, disabled: 0x1A3632, border: 0x2E5E57, softBorder: 0x24504A)
        case .green: Shades(base: 0x0A1F12, surface: 0x12331E, highlight: 0x1A4429, selected: 0x1F4D30, disabled: 0x163321, border: 0x2B5E3D, softBorder: 0x214B30)
        case .ocean: Shades(base: 0x0A1726, surface: 0x12273C, highlight: 0x1A3752, selected: 0x1F405E, disabled: 0x172B40, border: 0x2D5273, softBorder: 0x22415D)
        case .violet: Shades(base: 0x161028, surface: 0x241A3D, highlight: 0x322554, selected: 0x3A2C60, disabled: 0x271E3E, border: 0x4C3B76, softBorder: 0x3A2D5C)
        case .rose: Shades(base: 0x220F15, surface: 0x371A23, highlight: 0x492430, selected: 0x532B38, disabled: 0x381F27, border: 0x693A49, softBorder: 0x522C39)
        case .plain: Shades(base: 0x000000, surface: 0x161618, highlight: 0x242427, selected: 0x2C2F33, disabled: 0x1E1E21, border: 0x3C3C42, softBorder: 0x2B2B30)
        }
    }
}

// The chosen background travels with the screen, like light and dark mode do.
// That way every colour changes at once, without closing any page.
struct AppBackgroundTrait: UITraitDefinition {
    static let defaultValue = 0
    static let affectsColorAppearance = true
}

extension UITraitCollection {
    var appBackground: AppBackground { AppBackground(rawValue: self[AppBackgroundTrait.self]) ?? .standard }
}

private struct AppBackgroundKey: UITraitBridgedEnvironmentKey {
    static let defaultValue = 0

    static func read(from traits: UITraitCollection) -> Int { traits[AppBackgroundTrait.self] }
    static func write(to traits: inout UIMutableTraits, value: Int) { traits[AppBackgroundTrait.self] = value }
}

extension EnvironmentValues {
    var appBackground: Int {
        get { self[AppBackgroundKey.self] }
        set { self[AppBackgroundKey.self] = newValue }
    }
}

// Light or dark and the background, in the settings.
struct AppearanceCard: View {
    @AppStorage(AppPreferences.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(AppPreferences.background) private var background = 0
    @Environment(SessionStore.self) private var session: SessionStore?

    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                Text("Appearance")
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Picker("Appearance", selection: $appearance) {
                    ForEach(AppAppearance.allCases) { Text($0.rawValue).tag($0.rawValue) }
                }
                .pickerStyle(.segmented)

                Text("Background")
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: MASpacing.sm, alignment: .top)], spacing: MASpacing.sm) {
                    ForEach(AppBackground.allCases) { option in swatch(option) }
                }
            }
        }
    }

    private func swatch(_ option: AppBackground) -> some View {
        let isUnlocked = option.isUnlocked(for: session?.currentUser)
        let isSelected = isUnlocked && background == option.rawValue
        return Button {
            if isUnlocked { background = option.rawValue }
        } label: {
            VStack(spacing: MASpacing.xs) {
                // The light side and the dark side of the background.
                HStack(spacing: 0) {
                    Color(light: option.light.base, dark: option.light.base)
                    Color(light: option.dark.highlight, dark: option.dark.highlight)
                }
                .clipShape(RoundedRectangle(cornerRadius: MARadius.sm, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: MARadius.sm, style: .continuous)
                        .stroke(isSelected ? Color.ma.primary : Color.ma.borderInk, lineWidth: isSelected ? 3 : 1)
                }
                .overlay {
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title2)
                            .foregroundStyle(Color.ma.textOnPrimary, Color.ma.primary)
                    } else if !isUnlocked {
                        Image(systemName: "lock.circle.fill")
                            .font(.title2)
                            .foregroundStyle(Color.ma.textPrimary, Color.ma.bgSurface)
                    }
                }
                .frame(height: 48)
                Text(option.title)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textPrimary)
                    .multilineTextAlignment(.center)
                if let reward = option.reward, !isUnlocked {
                    Text("Level \(reward.level)")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isUnlocked ? "\(option.title) background"
                                       : "\(option.title) background, locked until level \(option.reward?.level ?? 1)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview("Themes · dark") {
    ScrollView {
        ForEach(AppBackground.allCases) { option in
            CardView { Text(option.title).foregroundStyle(Color.ma.textPrimary) }
                .padding()
                .background(Color.ma.bgBase)
                .environment(\.appBackground, option.rawValue)
        }
    }
    .preferredColorScheme(.dark)
}
