//
//  SignUpView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Sign up with a name, email, password and date of birth. Everyone starts as a
// player and can apply for another role later, from the profile.
struct SignUpView: View {
    @Binding var path: [AuthRoute]
    @Environment(SessionStore.self) private var session

    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var birthDate: Date?
    @State private var agreedToTerms = false
    @State private var isSubmitting = false

    private var nameValid: Bool {
        (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count)
    }

    private var canSubmit: Bool {
        nameValid && email.contains("@") && password.count >= 8
            && AgeRule.isOldEnough(birthDate) && agreedToTerms && !isSubmitting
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

                TermsToggle(isOn: $agreedToTerms)

                if let error = session.authErrorMessage {
                    ErrorBanner(message: error)
                }

                PrimaryButton(isSubmitting ? "Creating…" : "Sign up",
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
                                 password: password, birthDate: birthDate)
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
