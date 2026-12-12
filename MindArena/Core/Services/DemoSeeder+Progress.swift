//
//  DemoSeeder+Progress.swift
//  MindArena
//
//  Created by Mohamed Naeem on 12/12/2026.
//

import Foundation
import FirebaseFirestore

// Alex's match history and badges for the debug "Seed demo data" button.
extension DemoSeeder {
    static func seedProgress() async throws {
        let db = Firestore.firestore()
        // Alex's profile is only made the first time he signs in, so say so instead of skipping.
        guard let alexID = try await db.collection("users").whereField("email", isEqualTo: SeedData.player.email)
            .limit(to: 1).getDocuments().documents.first?.documentID else {
            throw NSError(domain: "DemoSeeder", code: 2, userInfo: [NSLocalizedDescriptionKey:
                "No profile for \(SeedData.player.email) yet. Sign in as Alex once, then seed again."])
        }
        let alex = db.collection("users").document(alexID)
        let batch = db.batch()

        // His name and XP like in the prototype, so the level card isn't empty.
        let player = SeedData.player
        batch.setData([
            "displayName": player.displayName,
            "level": player.level,
            "totalXP": player.totalXP
        ], forDocument: alex, merge: true)

        // Same ids every time, so seeding again doesn't add copies.
        for entry in SeedData.historyEntries {
            batch.setData(FirestoreProgressService.encode(entry),
                          forDocument: alex.collection("history").document("seed-\(entry.id)"))
        }
        for progress in SeedData.badgeProgress {
            batch.setData(["current": progress.current],
                          forDocument: alex.collection("badges").document(progress.badge.rawValue))
        }
        try await batch.commit()
    }
}
