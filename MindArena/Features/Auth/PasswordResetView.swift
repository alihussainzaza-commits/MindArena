//
//  PasswordResetView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Asks for an email and sends a reset link.
struct PasswordResetView: View {
    @Binding var path: [AuthRoute]
    @Environment(SessionStore.self) private var session

    @State private var email = ""
    @State private var isSubmitting = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Account help",
                             title: "Reset your password",
                             subtitle: "We'll email you a link to set a new password.")

                MATextField(title: "Email", text: $email,
                            placeholder: "you@example.com", icon: "envelope",
                            keyboard: .emailAddress, textContentType: .emailAddress)

                PrimaryButton(isSubmitting ? "Sending…" : "Send reset link",
                              icon: "paperplane",
                              isEnabled: email.contains("@") && !isSubmitting) {
                    isSubmitting = true
                    Task {
                        // We always go to the same confirmation screen so we
                        // don't reveal whether the email has an account.
                        try? await session.sendPasswordReset(email: email)
                        isSubmitting = false
                        path.append(.resetEmailSent(email: email))
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Password reset")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        PasswordResetView(path: .constant([])).environment(SessionStore())
    }
}
