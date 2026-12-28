//
//  ProfileSettings.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// MARK: - Account details

// Edit the display name and email.
struct AccountDetailsView: View {
    @Environment(SessionStore.self) private var session

    @State private var displayName = ""
    @State private var email = ""
    @State private var showSaved = false
    @State private var savedMessage = "Account saved"

    private var nameValid: Bool {
        (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count)
    }

    private var canSave: Bool {
        nameValid && email.contains("@")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Settings",
                             title: "Account details",
                             subtitle: "Update your name and email.")

                VStack(spacing: MASpacing.md) {
                    MATextField(title: "Display name", text: $displayName,
                                placeholder: "2–30 characters", icon: "person",
                                textContentType: .nickname)
                    MATextField(title: "Email", text: $email,
                                placeholder: "you@example.com", icon: "envelope",
                                keyboard: .emailAddress, textContentType: .emailAddress)
                }

                Label("A new email is only used after you verify it.",
                      systemImage: "info.circle")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)

                if showSaved {
                    Label(savedMessage, systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textCorrect)
                }

                if let error = session.authErrorMessage {
                    Label(error, systemImage: "xmark.circle.fill")
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textError)
                }

                PrimaryButton("Save changes", icon: "checkmark", isEnabled: canSave) {
                    Task { await save() }
                }

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("Security")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    NavigationLink { ChangePasswordView() } label: {
                        ListRow(title: "Change password", detail: "Needs your current password",
                                icon: "lock", tint: Color.ma.general, trailing: "Change")
                    }
                    NavigationLink { DeleteAccountView() } label: {
                        ListRow(title: "Delete account", detail: "Removes your profile and progress",
                                icon: "trash", tint: Color.ma.creativity, trailing: "Delete")
                    }
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Account details")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Fill the fields with the current values.
            if let user = session.currentUser {
                displayName = user.displayName
                email = user.email
            }
        }
    }

    // The name saves straight away. A new email waits for verification.
    private func save() async {
        session.updateProfile {
            $0.displayName = displayName.trimmingCharacters(in: .whitespaces)
        }
        savedMessage = "Account saved"
        let newEmail = email.trimmingCharacters(in: .whitespaces)
        if newEmail.caseInsensitiveCompare(session.currentUser?.email ?? "") != .orderedSame {
            guard await session.requestEmailChange(to: newEmail) else { return }
            savedMessage = "Account saved. Check \(newEmail) to confirm the new email."
        }
        withAnimation { showSaved = true }
    }
}

// MARK: - Accessibility & preferences

// Motion, sound, text size and age range. Saved on the device and copied onto
// the user so other screens can read them.
struct AccessibilitySettingsView: View {
    @Environment(SessionStore.self) private var session

    @AppStorage(AppPreferences.reducedMotion) private var reducedMotion = false
    @AppStorage(AppPreferences.soundOn) private var soundOn = true
    @AppStorage(AppPreferences.textSize) private var textSizeRaw = TextSizePref.medium.rawValue
    @AppStorage(AppPreferences.ageRange) private var ageRangeRaw = AgeRange.a18to24.rawValue

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Settings",
                             title: "Appearance & preferences",
                             subtitle: "Tune MindArena to how you play best.")

                AppearanceCard()

                CardView {
                    VStack(spacing: MASpacing.md) {
                        Toggle(isOn: $reducedMotion) {
                            settingLabel("Reduced motion", "Minimise animations across the app.")
                        }
                        Divider().overlay(Color.ma.borderSoft)
                        Toggle(isOn: $soundOn) {
                            settingLabel("Sound effects", "Play sounds for answers and results.")
                        }
                    }
                    .tint(Color.ma.primary)
                }

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        settingLabel("Text size", "Larger text is easier to read.")
                        Picker("Text size", selection: $textSizeRaw) {
                            ForEach(TextSizePref.allCases) { size in
                                Text(size.rawValue).tag(size.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        settingLabel("Age range", "Only adjusts recommended practice difficulty. No birth date is stored and competition scoring is never affected.")
                        Picker("Age range", selection: $ageRangeRaw) {
                            ForEach(AgeRange.allCases) { range in
                                Text(range.rawValue).tag(range.rawValue)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Color.ma.textLink)
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Preferences")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: reducedMotion) { mirrorToProfile() }
        .onChange(of: soundOn) {
            mirrorToProfile()
            // Plays one so the user hears what they turned on.
            SoundPlayer.shared.play(.correct)
        }
        .onChange(of: textSizeRaw) { mirrorToProfile() }
        .onChange(of: ageRangeRaw) { mirrorToProfile() }
    }

    private func settingLabel(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Text(detail)
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // Copies the settings onto the current user.
    private func mirrorToProfile() {
        session.updateProfile { user in
            user.prefs.reducedMotion = reducedMotion
            user.prefs.soundOn = soundOn
            user.prefs.textSize = TextSizePref(rawValue: textSizeRaw) ?? .medium
            user.prefs.ageRange = AgeRange(rawValue: ageRangeRaw) ?? .a18to24
        }
    }
}

#Preview("Account details") {
    NavigationStack {
        AccountDetailsView()
            .environment({
                let store = SessionStore()
                store.debugSignIn(as: SeedData.player)
                return store
            }())
    }
}

#Preview("Accessibility") {
    NavigationStack {
        AccessibilitySettingsView()
            .environment(SessionStore())
    }
}
