//
//  FirestoreCatalogService.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 11/12/2026.
//

import Foundation
import FirebaseCore
import FirebaseFirestore

// Reads the categories from Firestore. Previews have no Firebase set up,
// so they (and any failed load) fall back to the sample data.
struct FirestoreCatalogService: CatalogServiceProtocol {
    private var isFirebaseReady: Bool { FirebaseApp.app() != nil }

    func categories() async -> [Category] {
        guard isFirebaseReady else { return SeedData.categories }
        do {
            let snapshot = try await Firestore.firestore().collection("categories")
                .whereField("isActive", isEqualTo: true)
                .getDocuments()
            let loaded = snapshot.documents
                .compactMap { Self.decode($0.data(), id: $0.documentID) }
                .sorted { $0.order < $1.order }
                .map(\.category)
            return loaded.isEmpty ? SeedData.categories : loaded
        } catch {
            return SeedData.categories
        }
    }

    func quizzes(for category: CategoryToken) async -> [QuizSummary] {
        // Quizzes move to Firestore with the quiz creator work, until then
        // we keep showing the sample ones.
        SeedData.quizzes(for: category)
    }

    // MARK: Firestore mapping

    private static func decode(_ data: [String: Any], id: String) -> (category: Category, order: Int)? {
        guard let name = data["name"] as? String,
              let tokenRaw = data["colorToken"] as? String,
              let token = CategoryToken(rawValue: tokenRaw) else { return nil }
        let category = Category(
            id: id, name: name,
            detail: data["description"] as? String ?? "",
            token: token,
            icon: data["icon"] as? String ?? "questionmark",
            isActive: data["isActive"] as? Bool ?? true
        )
        return (category, data["order"] as? Int ?? 0)
    }

    static func encode(_ category: Category, order: Int) -> [String: Any] {
        [
            "name": category.name,
            "description": category.detail,
            "colorToken": category.token.rawValue,
            "icon": category.icon,
            "isActive": category.isActive,
            "order": order
        ]
    }
}

// Writes the starting data the app needs into Firestore. Only used from
// the debug button on the admin profile.
enum DemoSeeder {
    static func seedCategories() async throws {
        let db = Firestore.firestore()
        let batch = db.batch()
        for (index, category) in SeedData.categories.enumerated() {
            let ref = db.collection("categories").document(category.id)
            batch.setData(FirestoreCatalogService.encode(category, order: index), forDocument: ref, merge: true)
        }
        try await batch.commit()
    }
}
