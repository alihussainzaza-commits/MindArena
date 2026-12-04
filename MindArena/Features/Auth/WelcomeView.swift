//
//  WelcomeView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Where signed-out users start. Holds the navigation for the login, sign-up,
// guest and password-reset screens.
enum AuthRoute: Hashable {
    case login
    case signUp
    case guestJoin
    case passwordReset
    case resetEmailSent(email: String)
}

struct WelcomeView: View {
    @State private var path: [AuthRoute] = []

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: MASpacing.xl) {
                    Spacer(minLength: MASpacing.xl)

                    VStack(spacing: MASpacing.lg) {
                        BrandLogo(size: 104)
                        BrandWordmark()
                    }

                    HStack(spacing: MASpacing.sm) {
                        Chip(title: "Live rooms", icon: "person.2")
                        Chip(title: "AI rival", icon: "cpu")
                        Chip(title: "Tournaments", icon: "trophy")
                    }

                    VStack(spacing: MASpacing.md) {
                        PrimaryButton("Sign up", icon: "person.badge.plus") {
                            path.append(.signUp)
                        }
                        SecondaryButton("Login", icon: "rectangle.portrait.and.arrow.right") {
                            path.append(.login)
                        }
                        TextLink("Join with a game code") {
                            path.append(.guestJoin)
                        }
                    }
                    .padding(.top, MASpacing.sm)

                    Spacer(minLength: MASpacing.xl)
                }
                .padding(.horizontal, MASpacing.page)
                .frame(maxWidth: MASpacing.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .maScreenBackground()
            .navigationDestination(for: AuthRoute.self) { route in
                destination(for: route)
            }
        }
    }

    @ViewBuilder
    private func destination(for route: AuthRoute) -> some View {
        switch route {
        case .login:
            LoginView(path: $path)
        case .signUp:
            SignUpView(path: $path)
        case .guestJoin:
            GuestJoinView()
        case .passwordReset:
            PasswordResetView(path: $path)
        case .resetEmailSent(let email):
            ResetEmailSentView(email: email, path: $path)
        }
    }
}

#Preview("Light") {
    WelcomeView()
        .environment(SessionStore())
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    WelcomeView()
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
