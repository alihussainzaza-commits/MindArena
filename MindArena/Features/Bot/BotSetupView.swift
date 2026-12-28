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
            ScreenHeader(title: "Play Atlas", subtitle: "He adapts to you.", character: .atlas)

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("Category")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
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
                .cardSurface(Color.ma.bgSurface, radius: MARadius.md)
            }

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text("Difficulty")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                SegmentedTabs(options: BotStart.allCases, titleFor: \.title, selection: $setup.start)
            }

            InfoNote(text: "Up to \(setup.questionCount) questions · \(setup.timerSeconds)s each. Doesn't change your rank.")

            VStack(spacing: MASpacing.sm) {
                PrimaryButton("Play", icon: "play.fill") { matchSetup = setup }
                NavigationLink(value: BotRoute.history) {
                    ButtonLabel(title: "Past games", icon: "clock.arrow.circlepath", style: .secondary)
                }
                .buttonStyle(.pressable)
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
