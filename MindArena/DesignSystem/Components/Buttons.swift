//
//  Buttons.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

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
            HStack(spacing: MASpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                }
                Text(title)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: MASize.buttonLarge)
            .foregroundStyle(isEnabled ? Color.ma.textOnPrimary : Color.ma.textMuted)
            .background(isEnabled ? Color.ma.primary : Color.ma.bgDisabled)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        }
        .disabled(!isEnabled)
    }
}

// Lighter button with a border, for secondary actions.
struct SecondaryButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    init(_ title: String, icon: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: MASpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                }
                Text(title)
                    .font(.headline)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: MASize.buttonLarge)
            .foregroundStyle(Color.ma.textPrimary)
            .background(Color.ma.bgSurface)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                    .stroke(Color.ma.borderInk, lineWidth: 1)
            )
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
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.ma.textLink)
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
