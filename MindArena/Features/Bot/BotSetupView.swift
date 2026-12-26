//
//  BotSetupView.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

struct BotSetupView: View {
    @State private var setup = BotSetup()
    @State private var matchSetup: BotSetup?

    private var categoryName: String {
        SeedData.categories.first { $0.token == setup.category }?.name ?? ""
    }

    var body: some View {
        RoomScreen(navigationTitle: "Bot opponent") {
            ScreenHeader(contextLabel: "Player · Solo challenge", title: "Meet your AI rival")

            CardView {
                HStack(spacing: MASpacing.md) {
                    AtlasView(mood: .neutral)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Outsmart the bot.")
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text("Atlas adapts to every answer you give.")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                    Spacer()
                }
            }
            .accessibilityElement(children: .combine)

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("Challenge category")
                    .font(MAFont.caption.weight(.medium))
                    .foregroundStyle(Color.ma.textMuted)
                // Own label, so a long name isn't cut off when the text is very large.
                Menu {
                    Picker("Category", selection: $setup.category) {
                        ForEach(SeedData.categories, id: \.token) { Text($0.name).tag($0.token) }
                    }
                } label: {
                    HStack(spacing: MASpacing.xs) {
                        Text(categoryName)
                            .multilineTextAlignment(.leading)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption)
                            .accessibilityHidden(true)
                    }
                    .font(.body)
                    .foregroundStyle(Color.ma.textLink)
                    .padding(.vertical, MASpacing.sm)
                    .frame(minHeight: MASize.input)
                }
                .accessibilityLabel("Category")
                .accessibilityValue(categoryName)
                .padding(.horizontal, MASpacing.md)
                .background(Color.ma.bgSurface)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous).stroke(Color.ma.borderInk, lineWidth: 1))
            }

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("Starting difficulty")
                    .font(MAFont.caption.weight(.medium))
                    .foregroundStyle(Color.ma.textMuted)
                SegmentedTabs(options: BotStart.allCases, titleFor: \.title, selection: $setup.start)
            }

            CardView(fill: Color.ma.bgSurface) {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Text("\(setup.setTitle) · \(categoryName)")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("Practice set · Up to \(setup.questionCount) questions · \(setup.timerSeconds) seconds each")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                    Text("Starting difficulty: \(setup.start.title). Atlas adjusts as you play.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)

            InfoNote(text: "Practice XP and accuracy badges are separate from multiplayer rankings.", icon: "info.circle")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Start bot challenge", icon: "play.fill") { matchSetup = setup }
                NavigationLink(value: BotRoute.history) {
                    ButtonLabel(title: "View previous bot matches", icon: "clock.arrow.circlepath", style: .secondary)
                }
                .buttonStyle(.plain)
            }
        }
        // Extra room at the bottom so the tab bar doesn't cover the last button.
        .contentMargins(.bottom, MASpacing.xl * 3, for: .scrollContent)
        .fullScreenCover(item: $matchSetup) { setup in
            BotFlowView(setup: setup)
        }
    }
}

extension BotSetup: Identifiable {
    var id: String { "\(category.rawValue)-\(start.rawValue)-\(questionCount)" }
}

#Preview("Bot setup · dark") {
    NavigationStack { BotSetupView().botDestinations() }
        .preferredColorScheme(.dark)
}

#Preview("Bot setup · light") {
    NavigationStack { BotSetupView().botDestinations() }
        .preferredColorScheme(.light)
}

#Preview("Bot setup · large text") {
    NavigationStack { BotSetupView().botDestinations() }
        .dynamicTypeSize(.accessibility3)
}
