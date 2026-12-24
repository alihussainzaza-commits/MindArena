//
//  CategoriesViews.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// MARK: - All categories

// Shows every category in a grid.
struct AllCategoriesView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var model = CatalogViewModel()

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: sizeClass == .regular ? 220 : 150), spacing: MASpacing.md)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Player",
                             title: "All categories",
                             subtitle: "Pick a theme to explore its quizzes.")
                LazyVGrid(columns: columns, spacing: MASpacing.md) {
                    ForEach(model.categories) { category in
                        NavigationLink(value: HomeRoute.category(category)) {
                            CategoryTile(category: category)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("All categories")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.loadCategories() }
    }
}

// MARK: - Category quizzes

// Lists the quizzes in one category, with a search box.
struct CategoryQuizzesView: View {
    let category: Category
    @State private var model = CatalogViewModel()
    @State private var quizzes: [QuizSummary] = []
    @State private var isLoading = true
    @State private var searchText = ""

    // Filters the list by the search text.
    private var filtered: [QuizSummary] {
        guard !searchText.trimmingCharacters(in: .whitespaces).isEmpty else { return quizzes }
        return quizzes.filter { $0.title.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(contextLabel: "Category · \(category.name)",
                             title: category.name,
                             subtitle: category.detail)

                if isLoading {
                    ProgressView("Loading quizzes…")
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else if quizzes.isEmpty {
                    EmptyStateView(icon: "tray",
                                   title: "No quizzes yet",
                                   message: "New quizzes for this category will show here.")
                } else if filtered.isEmpty {
                    EmptyStateView(icon: "magnifyingglass",
                                   title: "No results",
                                   message: "No quizzes match “\(searchText)”. Try another search.")
                } else {
                    VStack(spacing: MASpacing.sm) {
                        ForEach(filtered) { quiz in
                            NavigationLink(value: HomeRoute.difficulty(category, quiz)) {
                                QuizRow(quiz: quiz, tint: category.color)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle(category.name)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $searchText, prompt: "Search quizzes")
        .task {
            quizzes = await model.quizzes(for: category.token)
            isLoading = false
        }
    }
}

// A quiz in the list, showing its difficulty, question count and timer.
struct QuizRow: View {
    let quiz: QuizSummary
    var tint: Color

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Image(systemName: "list.bullet.rectangle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(width: MASize.iconTile, height: MASize.iconTile)
                .background(tint)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(quiz.title)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(quiz.difficulty.title) · \(quiz.questionCount) questions · \(quiz.timePerQuestion)s each")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

#Preview("All categories") {
    NavigationStack {
        AllCategoriesView()
    }
}

#Preview("Category quizzes") {
    NavigationStack {
        CategoryQuizzesView(category: SeedData.categories[0])
    }
}
