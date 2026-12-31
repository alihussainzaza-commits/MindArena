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
    // On the white header the field is darker and flat.
    var isInHeader = false
    // Room codes: capital letters, and iOS doesn't correct them.
    var isCode = false
    // For longer answers: the field is this many lines high and grows while typing.
    var lines = 1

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
                    Button {
                        revealed.toggle()
                    } label: {
                        Image(systemName: revealed ? "eye.slash" : "eye")
                            .contentTransition(.symbolEffect(.replace))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.ma.textMuted)
                        .accessibilityLabel(revealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, MASpacing.md)
            .padding(.vertical, lines > 1 ? MASpacing.md : 0)
            .frame(minHeight: MASize.input, maxHeight: lines > 1 ? nil : MASize.input)
            // Tapping the empty part of a big field also starts typing.
            .contentShape(Rectangle())
            .onTapGesture { focused = true }
            .cardSurface(isInHeader ? Color.ma.bgHighlight : Color.ma.bgSurface, edge: isInHeader ? .clear : Color.ma.edge)
        }
    }

    // Shows a SecureField while hidden, otherwise a normal TextField.
    @ViewBuilder
    private var field: some View {
        Group {
            if isSecure && !revealed {
                SecureField(placeholder, text: $text)
            } else if lines > 1 {
                TextField(placeholder, text: $text, axis: .vertical)
                    .lineLimit(lines...(lines * 3))
            } else {
                TextField(placeholder, text: $text)
            }
        }
        .focused($focused)
        .foregroundStyle(Color.ma.textPrimary)
        .keyboardType(keyboard)
        .textContentType(textContentType)
        .autocorrectionDisabled(isCode || isSecure || keyboard == .emailAddress)
        // Passwords must stay exactly as typed, even when shown, or the first letter gets capitalised.
        .textInputAutocapitalization(isSecure || keyboard == .emailAddress ? .never : isCode ? .characters : .sentences)
    }
}
