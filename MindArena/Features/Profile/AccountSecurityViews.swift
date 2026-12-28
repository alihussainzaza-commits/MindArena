//
//  AccountSecurityViews.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 11/12/2026.
//

import SwiftUI

// MARK: - Change password

// Asks for the current password first, because Firebase needs a recent login.
struct ChangePasswordView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var current = ""
    @State private var newPassword = ""
    @State private var confirm = ""
    @State private var isSaving = false
    @State private var saved = false

    private var canSave: Bool {
        current.count >= 8 && newPassword.count >= 8 && newPassword == confirm && !isSaving
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Account · Security",
                             title: "Change password",
                             subtitle: "Use at least 8 characters.")

                VStack(spacing: MASpacing.md) {
                    MATextField(title: "Current password", text: $current,
                                placeholder: "Your current password", icon: "lock",
                                isSecure: true, textContentType: .password)
                    MATextField(title: "New password", text: $newPassword,
                                placeholder: "At least 8 characters", icon: "lock",
                                isSecure: true, textContentType: .newPassword)
                    MATextField(title: "Confirm new password", text: $confirm,
                                placeholder: "Type it again", icon: "lock",
                                isSecure: true, textContentType: .newPassword)
                }

                if !confirm.isEmpty && newPassword != confirm {
                    Label("The new passwords don't match.", systemImage: "exclamationmark.triangle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textWarning)
                }
                if let error = session.authErrorMessage {
                    Label(error, systemImage: "xmark.circle.fill")
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textError)
                }
                if saved {
                    Label("Password changed", systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textCorrect)
                }

                PrimaryButton(isSaving ? "Saving…" : "Change password",
                              icon: "checkmark", isEnabled: canSave) {
                    Task {
                        isSaving = true
                        saved = await session.changePassword(current: current, new: newPassword)
                        isSaving = false
                        if saved {
                            current = ""; newPassword = ""; confirm = ""
                        }
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Password")
        .onAppear { session.authErrorMessage = nil }
    }
}

// MARK: - Delete account

// Confirm screen, then the "Account deleted" screen before going to Welcome.
struct DeleteAccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var isDeleting = false
    @State private var deleted = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                if deleted {
                    deletedContent
                } else {
                    confirmContent
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Delete account")
        .navigationBarBackButtonHidden(deleted)
        .onAppear { session.authErrorMessage = nil }
    }

    @ViewBuilder
    private var confirmContent: some View {
        ScreenHeader(contextLabel: "Account · Confirmation",
                     title: "Delete your account?",
                     subtitle: nil)

        CardView {
            Label("This removes your profile and personal progress. Historical standings retain an anonymised entry. You must verify your identity before deletion.",
                  systemImage: "exclamationmark.triangle")
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
        }

        MATextField(title: "Password", text: $password,
                    placeholder: "Enter your password to confirm", icon: "lock",
                    isSecure: true, textContentType: .password)

        if let error = session.authErrorMessage {
            Label(error, systemImage: "xmark.circle.fill")
                .font(MAFont.caption.weight(.medium))
                .foregroundStyle(Color.ma.textError)
        }

        DestructiveButton(title: isDeleting ? "Deleting…" : "Confirm account deletion",
                          icon: "trash") {
            guard password.count >= 8, !isDeleting else { return }
            Task {
                isDeleting = true
                let ok = await session.deleteAccount(password: password)
                isDeleting = false
                if ok { withAnimation { deleted = true } }
            }
        }
        .disabled(password.count < 8 || isDeleting)

        SecondaryButton("Cancel", icon: "xmark") { dismiss() }
    }

    @ViewBuilder
    private var deletedContent: some View {
        ScreenHeader(contextLabel: "Account · Confirmation",
                     title: "Account deleted",
                     subtitle: nil)

        CardView {
            Label("You have been signed out. Historical standings show \"Deleted player\" rather than your identity.",
                  systemImage: "checkmark.circle")
                .font(MAFont.body)
                .foregroundStyle(Color.ma.textPrimary)
        }

        PrimaryButton("Return to welcome", icon: "house") {
            session.finishDeletion()
        }
    }
}

// MARK: - Guest to account

// Shown to a guest so they can keep their progress as a normal player.
struct GuestCreateAccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var agreedToTerms = false
    @State private var isSaving = false

    private var canSave: Bool {
        (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count)
            && email.contains("@") && password.count >= 8
            && agreedToTerms && !isSaving
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: MASpacing.lg) {
                    ScreenHeader(contextLabel: "Guest",
                                 title: "Keep your progress",
                                 subtitle: "Create an account and your score from this room stays with you.")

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

                    TermsToggle(isOn: $agreedToTerms)

                    if let error = session.authErrorMessage {
                        Label(error, systemImage: "xmark.circle.fill")
                            .font(MAFont.caption.weight(.medium))
                            .foregroundStyle(Color.ma.textError)
                    }

                    PrimaryButton(isSaving ? "Creating…" : "Create account",
                                  icon: "person.badge.plus", isEnabled: canSave) {
                        Task {
                            isSaving = true
                            let ok = await session.upgradeGuest(displayName: displayName,
                                                                email: email, password: password)
                            isSaving = false
                            if ok { dismiss() }
                        }
                    }
                }
                .padding(.horizontal, MASpacing.page)
                .padding(.top, MASpacing.xs)
                .padding(.bottom, MASpacing.xl)
                .frame(maxWidth: MASpacing.readableWidth)
                .frame(maxWidth: .infinity)
            }
            .maScreenBackground()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                }
            }
        }
        .onAppear {
            session.authErrorMessage = nil
            displayName = session.currentUser?.displayName ?? ""
        }
    }
}

// MARK: - Previews

private func previewStore(_ user: AppUser) -> SessionStore {
    let store = SessionStore()
    store.debugSignIn(as: user)
    return store
}

#Preview("Change password · dark") {
    NavigationStack { ChangePasswordView() }
        .environment(previewStore(SeedData.player))
        .preferredColorScheme(.dark)
}

#Preview("Change password · light") {
    NavigationStack { ChangePasswordView() }
        .environment(previewStore(SeedData.player))
        .preferredColorScheme(.light)
}

#Preview("Delete account · dark") {
    NavigationStack { DeleteAccountView() }
        .environment(previewStore(SeedData.player))
        .preferredColorScheme(.dark)
}

#Preview("Delete account · light") {
    NavigationStack { DeleteAccountView() }
        .environment(previewStore(SeedData.player))
        .preferredColorScheme(.light)
}

#Preview("Guest create account · dark") {
    GuestCreateAccountView()
        .environment(previewStore(AppUser(id: "guest", displayName: "Sam", email: "",
                                          role: .guest, isGuest: true)))
        .preferredColorScheme(.dark)
}

#Preview("Guest create account · light") {
    GuestCreateAccountView()
        .environment(previewStore(AppUser(id: "guest", displayName: "Sam", email: "",
                                          role: .guest, isGuest: true)))
        .preferredColorScheme(.light)
}
