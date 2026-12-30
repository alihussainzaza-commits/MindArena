//
//  TermsView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import SwiftUI

// One heading with its points, in the terms or the privacy policy.
struct TermsSection: Identifiable {
    let title: String
    let points: [String]
    var id: String { title }
}

enum TermsContent {
    static let updated = "30 December 2026"

    static let terms = [
        TermsSection(title: "Your account", points: [
            "You must be \(AgeRule.minimumAge) or older to use MindArena.",
            "Use your own email and keep your password private.",
            "Quiz Creator and Challenge Host accounts need an admin's approval. An admin can remove a role that is misused."
        ]),
        TermsSection(title: "Fair play", points: [
            "Answer by yourself. Don't cheat, use more than one account in a match or try to change your score.",
            "Choose a respectful name. Don't insult or bother other players.",
            "A host can remove a player from a room."
        ]),
        TermsSection(title: "Quizzes and media", points: [
            "Only add questions, images, audio and video that you made or are allowed to use.",
            "An admin reviews every quiz before it is published, and can return it.",
            "Check questions made with AI before you submit them, because they can be wrong."
        ]),
        TermsSection(title: "XP and badges", points: [
            "XP, levels and badges are only for fun. They have no money value."
        ]),
        TermsSection(title: "The app", points: [
            "MindArena is a university project. It can change, stop working or lose data."
        ]),
        TermsSection(title: "Changes to these terms", points: [
            "We may change these terms at any time. The date at the top shows the last update."
        ])
    ]

    static let privacy = [
        TermsSection(title: "What we save", points: [
            "Your display name, email, role and settings, including your age range.",
            "Your date of birth, to check that you are old enough and to suggest a difficulty.",
            "Your answers, scores, XP, badges and match history.",
            "The quizzes and media you create."
        ]),
        TermsSection(title: "Who can see it", points: [
            "Other players can see your name, level, XP and scores in rooms, tournaments and leaderboards.",
            "Admins can see your name, email and role requests.",
            "Your date of birth is never shown to other players.",
            "We don't sell your data or show ads."
        ]),
        TermsSection(title: "Services we use", points: [
            "Google Firebase keeps your login and game data.",
            "Cloudinary keeps the media added to quizzes.",
            "Google Gemini gets the topic, settings and current questions of a quiz when its creator asks for AI questions."
        ]),
        TermsSection(title: "Your choices", points: [
            "Change your name, email and settings in your profile at any time.",
            "Delete your account in Account details. This removes your login and profile, but results from old matches can stay."
        ])
    ]
}

// The terms and the privacy policy. With onAgree it also has an agree button.
struct TermsView: View {
    var onAgree: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Last updated \(TermsContent.updated)", title: "Terms and Privacy",
                             subtitle: "The rules for using MindArena and what happens to your data.")
                group("Terms and Conditions", TermsContent.terms)
                group("Privacy Policy", TermsContent.privacy)
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            if let onAgree {
                PrimaryButton("I agree", icon: "checkmark", action: onAgree)
                    .padding(.horizontal, MASpacing.page)
                    .padding(.vertical, MASpacing.sm)
                    .frame(maxWidth: MASpacing.readableWidth)
                    .frame(maxWidth: .infinity)
                    .background(Color.ma.bgBase)
            }
        }
        .maScreenBackground()
        .screenTitle("Terms and Privacy")
    }

    private func group(_ title: String, _ sections: [TermsSection]) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Color.ma.textPrimary)
                .accessibilityAddTraits(.isHeader)
            ForEach(sections) { section in
                CardView(fill: Color.ma.bgSurface) {
                    VStack(alignment: .leading, spacing: MASpacing.sm) {
                        Text(section.title)
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(section.points, id: \.self) { point in
                            HStack(alignment: .firstTextBaseline, spacing: MASpacing.sm) {
                                Text("•").accessibilityHidden(true)
                                Text(point).fixedSize(horizontal: false, vertical: true)
                            }
                            .font(MAFont.body)
                            .foregroundStyle(Color.ma.textPrimary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }
}

// Checkbox for agreeing before making an account, with a link to read the terms first.
struct TermsToggle: View {
    @Binding var isOn: Bool
    @State private var showTerms = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                isOn.toggle()
            } label: {
                HStack(spacing: MASpacing.sm) {
                    Image(systemName: isOn ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .foregroundStyle(isOn ? Color.ma.primary : Color.ma.textMuted)
                    Text("I agree to the Terms and Conditions and the Privacy Policy.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textPrimary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: MASize.hitTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.pressable)
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)

            Button {
                showTerms = true
            } label: {
                Label("Read the Terms and Privacy Policy", systemImage: "doc.text")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textLink)
                    .frame(minHeight: MASize.hitTarget)
            }
            .buttonStyle(.pressable)
        }
        .sheet(isPresented: $showTerms) {
            NavigationStack {
                TermsView {
                    isOn = true
                    showTerms = false
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showTerms = false }
                    }
                }
            }
        }
    }
}

#Preview("Terms · light") {
    NavigationStack { TermsView {} }
        .preferredColorScheme(.light)
}

#Preview("Terms · dark") {
    NavigationStack { TermsView() }
        .preferredColorScheme(.dark)
}
