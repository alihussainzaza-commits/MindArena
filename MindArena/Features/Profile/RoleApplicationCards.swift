//
//  RoleApplicationCards.swift
//  MindArena
//

import SwiftUI

// Lets a player apply to be a Quiz Creator or Challenge Host. Each card says
// what the role does, and an admin decides on the request.
struct RoleApplicationCards: View {
    @Environment(SessionStore.self) private var session
    @State private var sendingRole: UserRole?
    @State private var errorMessage: String?

    private var pending: UserRole? { session.currentUser?.pendingRoleRequest }

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text(pending == nil
                 ? "An admin checks every request. You can keep playing while you wait."
                 : "You can have one request at a time. You can keep playing while you wait.")
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)

            if let errorMessage { ErrorBanner(message: errorMessage) }

            ForEach(UserRole.openToApply) { card($0) }
        }
    }

    private func card(_ role: UserRole) -> some View {
        CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(spacing: MASpacing.md) {
                    Image(systemName: role.icon)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.ma.textPrimary)
                        .frame(width: MASize.iconTile, height: MASize.iconTile)
                        .background(Color.ma.bgSelected,
                                    in: RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(role.displayName)
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text(role.summary)
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("What you'll do")
                        .font(MAFont.caption.weight(.bold))
                    ForEach(role.responsibilities, id: \.self) { duty in
                        Label(duty, systemImage: "checkmark")
                            .font(MAFont.caption)
                    }
                }
                .foregroundStyle(Color.ma.textPrimary)

                PrimaryButton(buttonTitle(role), icon: pending == role ? "clock" : "paperplane",
                              isEnabled: pending == nil && sendingRole == nil) {
                    apply(for: role)
                }
            }
        }
    }

    private func buttonTitle(_ role: UserRole) -> String {
        if pending == role { return "Request pending" }
        return sendingRole == role ? "Sending…" : "Apply to be a \(role.displayName)"
    }

    private func apply(for role: UserRole) {
        guard sendingRole == nil else { return }
        sendingRole = role
        Task {
            await session.requestRole(role)
            // Shown here, so it doesn't also appear on the account screens.
            errorMessage = session.authErrorMessage
            session.authErrorMessage = nil
            sendingRole = nil
        }
    }
}

#Preview("Apply · light") {
    ScrollView { RoleApplicationCards().padding(MASpacing.page) }
        .maScreenBackground()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.player)
            return store
        }())
        .preferredColorScheme(.light)
}

#Preview("Request pending · dark") {
    ScrollView { RoleApplicationCards().padding(MASpacing.page) }
        .maScreenBackground()
        .environment({
            let store = SessionStore()
            var player = SeedData.player
            player.pendingRoleRequest = .quizCreator
            store.debugSignIn(as: player)
            return store
        }())
        .preferredColorScheme(.dark)
}
