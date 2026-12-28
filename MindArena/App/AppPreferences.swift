//
//  AppPreferences.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import SwiftUI

// The accessibility settings, saved on the phone so every screen can read them.
enum AppPreferences {
    static let reducedMotion = "pref.reducedMotion"
    static let soundOn = "pref.soundOn"
    static let textSize = "pref.textSize"
    static let ageRange = "pref.ageRange"
    // These two stay on the phone.
    static let appearance = "pref.appearance"
    static let background = "pref.background"

    // Signing in brings the user's own settings to this phone.
    static func save(_ prefs: UserPrefs, to defaults: UserDefaults = .standard) {
        defaults.set(prefs.reducedMotion, forKey: reducedMotion)
        defaults.set(prefs.soundOn, forKey: soundOn)
        defaults.set(prefs.textSize.rawValue, forKey: textSize)
        defaults.set(prefs.ageRange.rawValue, forKey: ageRange)
    }
}

extension TextSizePref {
    // Medium keeps the size from iOS settings. Small and Large move it from
    // there, so someone who already uses big text still gets big text.
    func applied(to system: DynamicTypeSize) -> DynamicTypeSize {
        let steps = switch self {
        case .small: -2
        case .medium: 0
        case .large: 3
        }
        let sizes = DynamicTypeSize.allCases
        guard let index = sizes.firstIndex(of: system) else { return system }
        return sizes[min(max(index + steps, 0), sizes.count - 1)]
    }
}

extension Transaction {
    @Entry var isFade = false
}

// A short fade that also works with reduced motion.
@MainActor
func withFade(_ change: () -> Void) {
    var transaction = Transaction(animation: .easeInOut(duration: 0.2))
    transaction.isFade = true
    withTransaction(transaction, change)
}

// Applies the background, text size and reduced motion settings to the whole app.
struct AppPreferencesModifier: ViewModifier {
    @Environment(\.dynamicTypeSize) private var systemSize
    @AppStorage(AppPreferences.textSize) private var textSizeRaw = TextSizePref.medium.rawValue
    @AppStorage(AppPreferences.appearance) private var appearance = AppAppearance.system.rawValue
    @AppStorage(AppPreferences.background) private var background = 0
    @ReducedMotion private var reduceMotion
    let user: AppUser?

    // Someone else on this phone may not have unlocked the saved background.
    private var allowedBackground: Int {
        let chosen = AppBackground(rawValue: background) ?? .standard
        return chosen.isUnlocked(for: user) ? chosen.rawValue : AppBackground.standard.rawValue
    }

    func body(content: Content) -> some View {
        content
            .dynamicTypeSize((TextSizePref(rawValue: textSizeRaw) ?? .medium).applied(to: systemSize))
            .fontDesign(.rounded)
            // Bar buttons and menus. Plain orange is too light to read on white.
            .tint(Color.ma.textAccent)
            .environment(\.appBackground, allowedBackground)
            .preferredColorScheme(AppAppearance(rawValue: appearance)?.colorScheme)
            .transaction { transaction in
                // A simple fade is fine, everything else is switched off.
                if reduceMotion && !transaction.isFade { transaction.animation = nil }
            }
    }
}
