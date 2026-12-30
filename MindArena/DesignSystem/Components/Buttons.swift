//
//  Buttons.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

extension EnvironmentValues {
    // Buttons next to each other get the same height, also when one has two lines.
    @Entry var buttonsFillHeight = false
}

// Main orange button for the most important action on a screen.
struct PrimaryButton: View {
    let title: String
    var icon: String?
    var isEnabled: Bool = true
    let action: () -> Void

    init(_ title: String, icon: String? = nil, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isEnabled = isEnabled
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ButtonLabel(title: title, icon: icon, style: isEnabled ? .primary : .disabled)
        }
        .buttonStyle(.pressable)
        .disabled(!isEnabled)
    }
}

// White (or dark) button for the less important action.
struct SecondaryButton: View {
    let title: String
    var icon: String?
    // A card has the same colour as the button, so there it's darker.
    var isInCard = false
    let action: () -> Void

    init(_ title: String, icon: String? = nil, isInCard: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.isInCard = isInCard
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ButtonLabel(title: title, icon: icon, style: .secondary, isInCard: isInCard)
        }
        .buttonStyle(.pressable)
    }
}

// The look of the buttons, also for links that can't use PrimaryButton.
struct ButtonLabel: View {
    enum Style { case primary, secondary, disabled, destructive }

    let title: String
    var icon: String?
    var style: Style = .primary
    var isInCard = false
    @Environment(\.buttonsFillHeight) private var fillsHeight

    var body: some View {
        HStack(spacing: MASpacing.sm) {
            if let icon {
                Image(systemName: icon)
            }
            Text(title)
        }
        .font(.headline.weight(.bold))
        .multilineTextAlignment(.center)
        .padding(.horizontal, MASpacing.md)
        .padding(.vertical, MASpacing.sm)
        .frame(maxWidth: .infinity)
        .frame(minHeight: MASize.button, maxHeight: fillsHeight ? .infinity : nil)
        .foregroundStyle(text)
        .cardSurface(fill, edge: edge)
        .contentShape(Rectangle())
    }

    private var text: Color {
        switch style {
        case .primary, .destructive: Color.ma.textOnPrimary
        case .secondary: Color.ma.textPrimary
        case .disabled: Color.ma.textMuted
        }
    }

    private var fill: Color {
        switch style {
        case .primary: Color.ma.primary
        case .secondary: isInCard ? Color.ma.bgHighlight : Color.ma.bgSurface
        case .disabled: Color.ma.bgDisabled
        case .destructive: Color.ma.wrong
        }
    }

    private var edge: Color {
        switch style {
        case .primary: Color.ma.primaryEdge
        case .secondary: Color.ma.edge
        case .disabled: Color.ma.bgDisabled
        case .destructive: Color.ma.wrongEdge
        }
    }
}

// Plain tappable text link.
struct TextLink: View {
    let title: String
    let action: () -> Void

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(Color.ma.textLink)
                .frame(minHeight: MASize.hitTarget)
                .contentShape(Rectangle())
        }
    }
}

#Preview {
    VStack(spacing: MASpacing.md) {
        PrimaryButton("Sign up", icon: "person.badge.plus") {}
        PrimaryButton("Disabled", isEnabled: false) {}
        SecondaryButton("Login", icon: "rectangle.portrait.and.arrow.right") {}
        TextLink("Join with a game code") {}
    }
    .padding()
    .maScreenBackground()
}
