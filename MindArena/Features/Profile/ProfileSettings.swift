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
    @State private var savedMessage = "Saved"

    private var nameValid: Bool {
        (2...30).contains(displayName.trimmingCharacters(in: .whitespaces).count)
    }

    private var canSave: Bool {
        nameValid && email.contains("@")
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(title: "Account details")

                VStack(spacing: MASpacing.md) {
                    MATextField(title: "Display name", text: $displayName,
                                placeholder: "2–30 characters", icon: "person",
                                textContentType: .nickname)
                    MATextField(title: "Email", text: $email,
                                placeholder: "you@example.com", icon: "envelope",
                                keyboard: .emailAddress, textContentType: .emailAddress)
                }

                AvatarColorCard()

                Label("Verify a new email to use it.",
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

                PrimaryButton("Save", icon: "checkmark", isEnabled: canSave) {
                    Task { await save() }
                }

                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Text("Security")
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    NavigationLink { ChangePasswordView() } label: {
                        ListRow(title: "Change password", detail: nil,
                                icon: "lock", tint: Color.ma.general, trailing: "Change")
                    }
                    NavigationLink { DeleteAccountView() } label: {
                        ListRow(title: "Delete account", detail: nil,
                                icon: "trash", tint: Color.ma.creativity, trailing: "Delete")
                    }
                }
                .buttonStyle(.pressable)
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Account details")
        .onAppear {
            // An error from another screen shouldn't show up here.
            session.authErrorMessage = nil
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
        savedMessage = "Saved"
        session.authErrorMessage = nil
        showSaved = false
        let newEmail = FirebaseAuthService.cleanEmail(email)
        if newEmail.caseInsensitiveCompare(session.currentUser?.email ?? "") != .orderedSame {
            guard await session.requestEmailChange(to: newEmail) else { return }
            savedMessage = "Saved. Check \(newEmail) to verify it."
        }
        withAnimation { showSaved = true }
    }
}

// The colour behind the user's initials, unlocked with a level.
private struct AvatarColorCard: View {
    @Environment(SessionStore.self) private var session

    // nil is the normal orange.
    private let options: [CategoryToken?] = [nil] + CategoryToken.allCases

    var body: some View {
        if let user = session.currentUser {
            if user.has(.sharpThinker) {
                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        Text("Avatar colour")
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 48), spacing: MASpacing.sm)], spacing: MASpacing.sm) {
                            ForEach(options, id: \.self) { option in choice(option, for: user) }
                        }
                    }
                }
            } else {
                LockedRow(reward: .sharpThinker)
            }
        }
    }

    private func choice(_ option: CategoryToken?, for user: AppUser) -> some View {
        let isSelected = user.prefs.avatarColor == option
        return Button {
            session.updateProfile { $0.prefs.avatarColor = option }
        } label: {
            AvatarInitials(name: user.displayName, size: 44, tint: option?.color ?? Color.ma.primary)
                .padding(4)
                .overlay { Circle().stroke(isSelected ? Color.ma.textPrimary : .clear, lineWidth: 2) }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(name(of: option))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func name(of option: CategoryToken?) -> String {
        switch option {
        case nil: "Orange"
        case .reasoning: "Blue"
        case .memory: "Purple"
        case .creativity: "Pink"
        case .language: "Teal"
        case .general: "Yellow"
        }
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
                ScreenHeader(title: "Preferences", character: .atlas)

                AppearanceCard()

                CardView {
                    VStack(spacing: MASpacing.md) {
                        Toggle(isOn: $reducedMotion) {
                            settingLabel("Reduced motion")
                        }
                        Divider().overlay(Color.ma.borderSoft)
                        Toggle(isOn: $soundOn) {
                            settingLabel("Sound effects")
                        }
                    }
                    .tint(Color.ma.primary)
                }

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        settingLabel("Text size")
                        HStack(spacing: MASpacing.sm) {
                            ForEach(TextSizePref.allCases) { sizeCard($0) }
                        }
                    }
                }

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        settingLabel("Age range", "Only changes the suggested difficulty.")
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
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Preferences")
        .onChange(of: reducedMotion) { mirrorToProfile() }
        .onChange(of: soundOn) {
            mirrorToProfile()
            // Plays one so the user hears what they turned on.
            SoundPlayer.shared.play(.correct)
        }
        .onChange(of: textSizeRaw) { mirrorToProfile() }
        .onChange(of: ageRangeRaw) { mirrorToProfile() }
    }

    // The letter shows how big the text gets.
    private func sizeCard(_ size: TextSizePref) -> some View {
        let isSelected = textSizeRaw == size.rawValue
        let points: CGFloat = switch size {
        case .small: 17
        case .medium: 23
        case .large: 31
        }
        return Button {
            textSizeRaw = size.rawValue
        } label: {
            VStack(spacing: 2) {
                Text("A")
                    .font(.system(size: points, weight: .heavy, design: .rounded))
                    .frame(height: 38, alignment: .bottom)
                Text(size.rawValue)
                    .font(MAFont.caption.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, MASpacing.sm)
            .background(isSelected ? Color.ma.primary : Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(size.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func settingLabel(_ title: String, _ detail: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            if let detail {
                Text(detail)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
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
