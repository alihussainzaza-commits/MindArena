//
//  LoginView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Email and password login, with a Show toggle, forgot-password link and an
// error message when the details don't match.
struct LoginView: View {
    @Binding var path: [AuthRoute]
    @Environment(SessionStore.self) private var session

    @State private var email = ""
    @State private var password = ""
    @State private var isSubmitting = false

    // Only let them tap Login once the fields look valid.
    private var canSubmit: Bool {
        email.contains("@") && password.count >= 8 && !isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Welcome back",
                             title: "Login",
                             subtitle: "Log in to continue.")

                VStack(spacing: MASpacing.md) {
                    MATextField(title: "Email", text: $email,
                                placeholder: "you@example.com", icon: "envelope",
                                keyboard: .emailAddress, textContentType: .emailAddress)
                    MATextField(title: "Password", text: $password,
                                placeholder: "At least 8 characters", icon: "lock",
                                isSecure: true, textContentType: .password)

                    HStack {
                        Spacer()
                        TextLink("Forgot password?") { path.append(.passwordReset) }
                    }
                }

                if let error = session.authErrorMessage {
                    ErrorBanner(message: error)
                }

                PrimaryButton(isSubmitting ? "Signing in…" : "Login",
                              icon: "rectangle.portrait.and.arrow.right",
                              isEnabled: canSubmit) {
                    submit()
                }

                HStack(spacing: MASpacing.xs) {
                    Text("New to MindArena?")
                        .font(MAFont.body)
                        .foregroundStyle(Color.ma.textMuted)
                    TextLink("Sign up") {
                        path.append(.signUp)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, MASpacing.page)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Login")
        // An error from another screen shouldn't show up here.
        .onAppear { session.authErrorMessage = nil }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func submit() {
        isSubmitting = true
        Task {
            await session.signIn(email: email, password: password)
            isSubmitting = false
        }
    }
}

// Red error message used on the login and sign-up screens.
struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: MASpacing.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
            Text(message)
                .font(MAFont.caption)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.ma.textError)
        .padding(MASpacing.md)
        .background(Color.ma.textError.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    NavigationStack {
        LoginView(path: .constant([]))
            .environment(SessionStore())
    }
}
