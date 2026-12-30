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
    @State private var birthDate: Date?
    @State private var agreedToTerms = false
    @State private var isSubmitting = false

    private var nameValid: Bool {
        (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count)
    }

    private var canSubmit: Bool {
        nameValid && email.contains("@") && password.count >= 8
            && AgeRule.isOldEnough(birthDate) && agreedToTerms
            && selectedRole != .admin && !isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(title: "Sign up")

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
                    BirthDateField(date: $birthDate)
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
                    Label("An admin must approve this. You can play while you wait.",
                          systemImage: "clock")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textWarning)
                }

                TermsToggle(isOn: $agreedToTerms)

                if let error = session.authErrorMessage {
                    ErrorBanner(message: error)
                }

                PrimaryButton(isSubmitting ? "Creating…" : "Sign up as \(selectedRole.displayName)",
                              icon: "person.badge.plus",
                              isEnabled: canSubmit) {
                    submit()
                }

                HStack(spacing: MASpacing.xs) {
                    Text("Have an account?")
                        .font(MAFont.body)
                        .foregroundStyle(Color.ma.textMuted)
                    TextLink("Login") { path = [.login] }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, MASpacing.page)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Sign up")
        // An error from another screen shouldn't show up here.
        .onAppear { session.authErrorMessage = nil }
            }

    private func submit() {
        guard let birthDate else { return }
        isSubmitting = true
        Task {
            await session.signUp(displayName: displayName, email: email,
                                 password: password, role: selectedRole, birthDate: birthDate)
            isSubmitting = false
        }
    }
}

#Preview {
    NavigationStack {
        SignUpView(path: .constant([]))
            .environment(SessionStore())
    }
}
