//
//  SignUpView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Sign up with a name, email, password and a role choice. Creator and host
// roles send an approval request. Admin can't be picked here.
struct SignUpView: View {
    @Binding var path: [AuthRoute]
    @Environment(SessionStore.self) private var session

    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var selectedRole: UserRole = .player
    @State private var agreedToTerms = false
    @State private var isSubmitting = false

    private var nameValid: Bool {
        (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count)
    }

    private var canSubmit: Bool {
        nameValid && email.contains("@") && password.count >= 8
            && agreedToTerms && selectedRole != .admin && !isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Create your account",
                             title: "Sign up",
                             subtitle: "Choose how you want to use MindArena.")

                VStack(spacing: MASpacing.md) {
                    MATextField(title: "Display name", text: $displayName,
                                placeholder: "2–30 characters", icon: "person",
                                textContentType: .nickname)
                    MATextField(title: "Email", text: $email,
                                placeholder: "you@example.com", icon: "envelope",
                                keyboard: .emailAddress, textContentType: .emailAddress)
                    MATextField(title: "Password", text: $password,
                                placeholder: "At least 8 characters", icon: "lock",
                                isSecure: true, textContentType: .newPassword)
                }

                Text("I want to…")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)

                VStack(spacing: MASpacing.sm) {
                    ForEach(UserRole.selectableAtSignUp) { role in
                        RadioCard(title: role.displayName,
                                  subtitle: role.signUpBlurb,
                                  icon: role.icon,
                                  isSelected: selectedRole == role) {
                            selectedRole = role
                        }
                    }
                }

                if selectedRole.requiresApproval {
                    Label("Your request goes to an admin for approval. You can play as a Player in the meantime.",
                          systemImage: "clock")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textWarning)
                }

                TermsToggle(isOn: $agreedToTerms)

                if let error = session.authErrorMessage {
                    ErrorBanner(message: error)
                }

                PrimaryButton(isSubmitting ? "Creating account…" : "Sign up as \(selectedRole.displayName)",
                              icon: "person.badge.plus",
                              isEnabled: canSubmit) {
                    submit()
                }

                HStack(spacing: MASpacing.xs) {
                    Text("Already have an account?")
                        .font(MAFont.body)
                        .foregroundStyle(Color.ma.textMuted)
                    TextLink("Login") { path.append(.login) }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, MASpacing.page)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Sign up")
        // An error from another screen shouldn't show up here.
        .onAppear { session.authErrorMessage = nil }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submit() {
        isSubmitting = true
        Task {
            await session.signUp(displayName: displayName, email: email,
                                 password: password, role: selectedRole)
            isSubmitting = false
        }
    }
}

// Checkbox for agreeing to the terms before signing up.
struct TermsToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: MASpacing.sm) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .foregroundStyle(isOn ? Color.ma.primary : Color.ma.textMuted)
                Text("I agree to the Terms and Privacy Policy.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textPrimary)
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

#Preview {
    NavigationStack {
        SignUpView(path: .constant([]))
            .environment(SessionStore())
    }
}
