//
//  MATextField.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Text field with a label on top and a Show button when it's a password.
struct MATextField: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""
    var icon: String?
    var isSecure: Bool = false
    var keyboard: UIKeyboardType = .default
    var textContentType: UITextContentType?

    @State private var revealed = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.xs) {
            Text(title)
                .font(MAFont.caption.weight(.medium))
                .foregroundStyle(Color.ma.textMuted)
            HStack(spacing: MASpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                        .foregroundStyle(Color.ma.textMuted)
                }
                field
                if isSecure {
                    Button(revealed ? "Hide" : "Show") { revealed.toggle() }
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textLink)
                        .accessibilityLabel(revealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, MASpacing.md)
            .frame(height: MASize.input)
            .background(Color.ma.bgSurface)
            .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                    .stroke(focused ? Color.ma.primary : Color.ma.borderInk,
                            lineWidth: focused ? 2 : 1)
            )
        }
    }

    // Shows a SecureField while hidden, otherwise a normal TextField.
    @ViewBuilder
    private var field: some View {
        Group {
            if isSecure && !revealed {
                SecureField(placeholder, text: $text)
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .focused($focused)
        .foregroundStyle(Color.ma.textPrimary)
        .keyboardType(keyboard)
        .textContentType(textContentType)
        .autocorrectionDisabled(isSecure || keyboard == .emailAddress)
        // Passwords must stay exactly as typed, even when shown, or the first letter gets capitalised.
        .textInputAutocapitalization(isSecure || keyboard == .emailAddress ? .never : .sentences)
    }
}
