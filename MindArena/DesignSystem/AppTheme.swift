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
// The numbers are what's saved on the phone, so new ones get the next free number.
// The order is the order they unlock in.
enum AppBackground: Int, CaseIterable, Identifiable {
    case standard = 0, green = 1, sunset = 6, teal = 7, ocean = 2, gold = 8, violet = 3, rose = 4, plain = 5

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .standard: "Default"
        case .green: "Green"
        case .sunset: "Sunset"
        case .teal: "Teal"
        case .ocean: "Ocean"
        case .gold: "Gold"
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
        case .sunset: .quickLearner
        case .teal: .puzzleBreaker
        case .ocean: .curiousChallenger
        case .gold: .arenaStrategist
        case .violet, .rose: .grandTactician
        }
    }

    func isUnlocked(for user: AppUser?) -> Bool {
        guard let reward, let user else { return true }
        return user.has(reward)
    }

    // One set for light mode and one for dark mode. Edge is the solid line under a card,
    // header is the coloured block at the top of the Play page.
    struct Shades {
        let base, surface, highlight, selected, disabled, border, softBorder, edge, header: UInt
    }

    var light: Shades {
        switch self {
        case .standard: Shades(base: 0xFFF6E6, surface: 0xFFFFFF, highlight: 0xF3EAD8, selected: 0xE3EFEA, disabled: 0xECE6DA, border: 0xCFC4AE, softBorder: 0xE6DED0, edge: 0xEADFC9, header: 0x15332F)
        case .green: Shades(base: 0xEAF6EC, surface: 0xFFFFFF, highlight: 0xDDEFE0, selected: 0xD9EFE0, disabled: 0xE0E9E1, border: 0xA9C6B1, softBorder: 0xD0E2D4, edge: 0xCBE0D0, header: 0x1B4A30)
        case .sunset: Shades(base: 0xFDF0E6, surface: 0xFFFFFF, highlight: 0xF7E3D4, selected: 0xF8E2D2, disabled: 0xEFE6DF, border: 0xDDB89C, softBorder: 0xEEDACB, edge: 0xF0D5C0, header: 0x6B3A1E)
        case .teal: Shades(base: 0xE8F6F4, surface: 0xFFFFFF, highlight: 0xDAEEEB, selected: 0xD6EEEA, disabled: 0xDFE9E7, border: 0xA6C8C3, softBorder: 0xCEE3E0, edge: 0xC8E0DC, header: 0x174A46)
        case .ocean: Shades(base: 0xEAF3FC, surface: 0xFFFFFF, highlight: 0xDCE9F7, selected: 0xD9E9F8, disabled: 0xE1E8F0, border: 0xA9C1DA, softBorder: 0xD0DEEC, edge: 0xCFDDEC, header: 0x17395C)
        case .gold: Shades(base: 0xFCF5D6, surface: 0xFFFFFF, highlight: 0xF3EAC4, selected: 0xF3E9C0, disabled: 0xECE6D0, border: 0xD4C38E, softBorder: 0xEAE0BC, edge: 0xEBDDAE, header: 0x5C4510)
        case .violet: Shades(base: 0xF4F0FC, surface: 0xFFFFFF, highlight: 0xEAE4F7, selected: 0xE8E2F8, disabled: 0xE9E5EF, border: 0xC2B4DE, softBorder: 0xE0D8EE, edge: 0xDCD3EE, header: 0x3D3070)
        case .rose: Shades(base: 0xFDF0F3, surface: 0xFFFFFF, highlight: 0xF8E4E9, selected: 0xF8E3E9, disabled: 0xEFE5E8, border: 0xDBB4BE, softBorder: 0xEEDADF, edge: 0xF0D6DD, header: 0x6B2C45)
        case .plain: Shades(base: 0xF6F6F8, surface: 0xFFFFFF, highlight: 0xEBEBEF, selected: 0xE7ECEE, disabled: 0xE8E8EC, border: 0xC0C0C9, softBorder: 0xDFDFE4, edge: 0xDDDDE3, header: 0x2A2B31)
        }
    }

    var dark: Shades {
        switch self {
        case .standard: Shades(base: 0x10141C, surface: 0x1D2331, highlight: 0x2B3345, selected: 0x2F3A50, disabled: 0x2B3345, border: 0x566079, softBorder: 0x333C50, edge: 0x080B10, header: 0x253050)
        case .green: Shades(base: 0x0E1612, surface: 0x1A2620, highlight: 0x283830, selected: 0x2A4035, disabled: 0x283830, border: 0x50685B, softBorder: 0x30443A, edge: 0x070C09, header: 0x1F5A3A)
        case .sunset: Shades(base: 0x1A130E, surface: 0x2A2019, highlight: 0x3D2F25, selected: 0x47362A, disabled: 0x3D2F25, border: 0x76604F, softBorder: 0x4A3A2E, edge: 0x0D0907, header: 0x7A4522)
        case .teal: Shades(base: 0x0C1615, surface: 0x172624, highlight: 0x243836, selected: 0x26413E, disabled: 0x243836, border: 0x4B6966, softBorder: 0x2C4442, edge: 0x060B0B, header: 0x1B5A55)
        case .ocean: Shades(base: 0x0C1520, surface: 0x182536, highlight: 0x25374D, selected: 0x274059, disabled: 0x25374D, border: 0x4B6683, softBorder: 0x2C415A, edge: 0x060B11, header: 0x1D4A73)
        case .gold: Shades(base: 0x17140A, surface: 0x262113, highlight: 0x38311E, selected: 0x423920, disabled: 0x38311E, border: 0x6E6446, softBorder: 0x443C26, edge: 0x0B0905, header: 0x6A5214)
        case .violet: Shades(base: 0x15121E, surface: 0x241F33, highlight: 0x352E4A, selected: 0x3B3355, disabled: 0x352E4A, border: 0x645A83, softBorder: 0x40385A, edge: 0x0A0810, header: 0x43357A)
        case .rose: Shades(base: 0x1A1115, surface: 0x2A1D23, highlight: 0x3D2C34, selected: 0x46313B, disabled: 0x3D2C34, border: 0x75596A, softBorder: 0x493640, edge: 0x0D080A, header: 0x7A3350)
        case .plain: Shades(base: 0x0C0C0E, surface: 0x1C1C1F, highlight: 0x2B2B30, selected: 0x303339, disabled: 0x2B2B30, border: 0x5C5C66, softBorder: 0x37373D, edge: 0x050506, header: 0x35363C)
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
                SegmentedTabs(options: AppAppearance.allCases.map(\.rawValue), titleFor: { $0 }, selection: $appearance)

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
                    Color(light: option.light.edge, dark: option.light.edge)
                    Color(light: option.dark.header, dark: option.dark.header)
                }
                .clipShape(Circle())
                .overlay {
                    Circle().strokeBorder(isSelected ? Color.ma.primary : Color.ma.borderInk, lineWidth: isSelected ? 5 : 1.5)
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
                .frame(width: 58, height: 58)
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
