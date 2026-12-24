//
//  ResetEmailSentView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Confirmation shown after asking for a reset link.
struct ResetEmailSentView: View {
    let email: String
    @Binding var path: [AuthRoute]

    var body: some View {
        VStack(spacing: MASpacing.lg) {
            Spacer()
            Image(systemName: "envelope.badge")
                .font(.system(size: 48))
                .foregroundStyle(Color.ma.highlight)
            Text("Check your inbox")
                .font(MAFont.pageTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text("If an account exists for \(email), we've sent a link to reset your password.")
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textMuted)
                .multilineTextAlignment(.center)
            Spacer()
            PrimaryButton("Back to login", icon: "rectangle.portrait.and.arrow.right") {
                path.removeAll()
                path.append(.login)
            }
        }
        .padding(.horizontal, MASpacing.page)
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .maScreenBackground()
        .navigationBarBackButtonHidden(true)
    }
}

#Preview {
    NavigationStack {
        ResetEmailSentView(email: "you@example.com", path: .constant([]))
    }
}
