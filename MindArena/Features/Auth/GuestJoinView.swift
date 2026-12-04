//
//  GuestJoinView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Lets someone join a room with a 6-character code and a nickname.
struct GuestJoinView: View {
    @Environment(SessionStore.self) private var session

    @State private var roomCode = ""
    @State private var nickname = ""
    @State private var isSubmitting = false

    private var canSubmit: Bool {
        roomCode.count == 6 && !nickname.trimmingCharacters(in: .whitespaces).isEmpty && !isSubmitting
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Guest",
                             title: "Join with a game code",
                             subtitle: "Enter the 6-character code your host shared.")

                VStack(spacing: MASpacing.md) {
                    MATextField(title: "Room code", text: $roomCode,
                                placeholder: "e.g. MIND42", icon: "number")
                        .textCase(.uppercase)
                        .onChange(of: roomCode) { _, newValue in
                            // Force upper case and cap the length at 6.
                            roomCode = String(newValue.uppercased().prefix(6))
                        }
                    MATextField(title: "Nickname", text: $nickname,
                                placeholder: "Shown to other players", icon: "person")
                }

                if let error = session.authErrorMessage {
                    ErrorBanner(message: error)
                }

                PrimaryButton(isSubmitting ? "Joining…" : "Join room",
                              icon: "arrow.right",
                              isEnabled: canSubmit) {
                    isSubmitting = true
                    Task {
                        await session.signInGuest(roomCode: roomCode, nickname: nickname)
                        isSubmitting = false
                    }
                }

                CardView {
                    Label("You'll play as a guest in this room only. After the match you can create an account to keep your progress.",
                          systemImage: "info.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .padding(.horizontal, MASpacing.page)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Guest join")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack {
        GuestJoinView().environment(SessionStore())
    }
}
