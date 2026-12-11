//
//  CatalogViewModel.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Loads the categories and quizzes for the home and category screens.
@MainActor
@Observable
final class CatalogViewModel {
    private(set) var categories: [Category] = []
    private(set) var isLoading = false

    private let service: CatalogServiceProtocol

    init(service: CatalogServiceProtocol? = nil) {
        self.service = service ?? FirestoreCatalogService()
    }

    func loadCategories() async {
        isLoading = true
        categories = await service.categories()
        isLoading = false
    }

    func quizzes(for category: CategoryToken) async -> [QuizSummary] {
        await service.quizzes(for: category)
    }
}
