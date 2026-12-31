//
//  DemoControls.swift
//  MindArena
//

import SwiftUI

// Asks how many demo players to add. Used in the lobby, on the event page and by the admin.
struct DemoFillButton: View {
    // Places nobody has taken yet.
    let free: Int
    var isInCard = false
    let add: (Int) async throws -> Void

    @State private var isAsking = false
    @State private var isAdding = false
    @State private var errorMessage: String?

    var body: some View {
        SecondaryButton(isAdding ? "Adding…" : free > 0 ? "Add demo players" : "Full",
                        icon: "person.badge.plus", isInCard: isInCard) { isAsking = true }
            .disabled(isAdding || free <= 0)
            .confirmationDialog("How many demo players?", isPresented: $isAsking, titleVisibility: .visible) {
                Button("Fill every place (\(free))") { fill(free) }
                if free > 2 { Button("Leave 2 places free (\(free - 2))") { fill(free - 2) } }
                if free > 7 { Button("Add 5") { fill(5) } }
                if free > 1 { Button("Add 1") { fill(1) } }
            } message: {
                Text("Real players need a free place to join.")
            }
            .alert("Couldn't add demo players", isPresented: Binding(
                get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
    }

    private func fill(_ count: Int) {
        isAdding = true
        Task {
            do { try await add(count) } catch { errorMessage = error.localizedDescription }
            isAdding = false
        }
    }
}

// Fills a tournament and starts it early.
struct DemoEventControls: View {
    let tournament: Tournament
    var isInCard = false
    let onChange: () async -> Void

    @State private var isStarting = false
    @State private var errorMessage: String?

    private let service = FirestoreTournamentService()

    var body: some View {
        VStack(spacing: MASpacing.sm) {
            DemoFillButton(free: tournament.maxPlayers - tournament.registeredCount, isInCard: isInCard) { count in
                try await service.addDemoPlayers(count, to: tournament)
                await onChange()
            }
            SecondaryButton(isStarting ? "Starting…" : "Start in \(Int(DemoDirector.startDelay)) seconds",
                            icon: "play.fill", isInCard: isInCard) { start() }
                .disabled(isStarting || tournament.registeredCount < 2)
        }
        .alert("Couldn't start it", isPresented: Binding(
            get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func start() {
        isStarting = true
        Task {
            do { try await service.startSoon(tournament) } catch { errorMessage = error.localizedDescription }
            await onChange()
            isStarting = false
        }
    }
}
