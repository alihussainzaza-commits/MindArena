//
//  RolePendingView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// The state of a role request.
enum RoleRequestStatus {
    case pending, approved, declined
}

// Shown after asking to become a Quiz Creator or Challenge Host. Handles the
// waiting, approved and declined states.
struct RolePendingView: View {
    let requestedRole: UserRole
    var status: RoleRequestStatus = .pending
    let onContinue: () -> Void

    private var icon: String {
        switch status {
        case .pending: "clock.badge.questionmark"
        case .approved: "checkmark.seal.fill"
        case .declined: "xmark.seal.fill"
        }
    }

    private var tint: Color {
        switch status {
        case .pending: Color.ma.textWarning
        case .approved: Color.ma.correct
        case .declined: Color.ma.textError
        }
    }

    private var title: String {
        switch status {
        case .pending: "Request sent"
        case .approved: "You're approved!"
        case .declined: "Request declined"
        }
    }

    private var message: String {
        switch status {
        case .pending:
            "Your \(requestedRole.displayName) request is with an admin. You can play as a Player while you wait — we'll notify you when it's reviewed."
        case .approved:
            "You're now a \(requestedRole.displayName). Your new tools are ready."
        case .declined:
            "Your \(requestedRole.displayName) request wasn't approved this time. You can keep playing as a Player and request again later."
        }
    }

    var body: some View {
        VStack(spacing: MASpacing.lg) {
            Spacer()
            Image(systemName: icon)
                .font(.system(size: 56))
                .foregroundStyle(tint)
            Text(title)
                .font(MAFont.pageTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text(message)
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textMuted)
                .multilineTextAlignment(.center)

            if status == .pending {
                Label("Status: Pending review", systemImage: "hourglass")
                    .font(MAFont.caption.weight(.medium))
                    .foregroundStyle(tint)
                    .padding(.horizontal, MASpacing.md)
                    .padding(.vertical, MASpacing.sm)
                    .background(tint.opacity(0.12))
                    .clipShape(Capsule())
            }

            Spacer()
            PrimaryButton("Continue to MindArena", icon: "arrow.right") {
                onContinue()
            }
        }
        .padding(.horizontal, MASpacing.page)
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .maScreenBackground()
    }
}

#Preview("Pending") {
    RolePendingView(requestedRole: .quizCreator) {}
}

#Preview("Approved") {
    RolePendingView(requestedRole: .challengeHost, status: .approved) {}
}
