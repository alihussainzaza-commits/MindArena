//
//  DemoDirector.swift
//  MindArena
//

import Foundation
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

// Plays for the demo players in tournaments while Demo mode is on. It runs on every
// signed-in phone, so changing accounts on one phone doesn't stop the demo.
@MainActor
@Observable
final class DemoDirector {
    static let shared = DemoDirector()
    // How long "Start now" counts down.
    static let startDelay: TimeInterval = 30

    private(set) var settings = DemoSettings()

    private let service = FirestoreTournamentService()
    private var settingsListener: ListenerRegistration?
    private var eventsListener: ListenerRegistration?
    // Tournaments with demo players, and a live copy of the ones being played.
    private var events: [String: Tournament] = [:]
    private var watchers: [String: Task<Void, Never>] = [:]
    private var snapshots: [String: TournamentSnapshot] = [:]
    // Loaded once per round. Empty while they load.
    private var questions: [String: [LiveQuestion]] = [:]
    private var sending: Set<String> = []

    private init() {}

    private static var config: DocumentReference { Firestore.firestore().collection("config").document("demo") }

    // Runs until the user signs out.
    func run() async {
        guard FirebaseApp.app() != nil, let uid = Auth.auth().currentUser?.uid else { return }
        ServerClock.start()
        settingsListener = Self.config.addSnapshotListener { [weak self] document, _ in
            guard let self, let document else { return }
            settings = Self.decode(document.data() ?? [:])
            if settings.isOn { listenToEvents() } else { stopEvents() }
        }
        // The host's phone goes first, the others only help if it's too late.
        let helperPatience = Double.random(in: 2...5)
        while !Task.isCancelled {
            if settings.isOn { step(uid: uid, helperPatience: helperPatience) }
            try? await Task.sleep(for: .seconds(1))
        }
        settingsListener?.remove()
        settingsListener = nil
        settings = DemoSettings()
        stopEvents()
    }

    func save(_ new: DemoSettings) async throws {
        guard FirebaseApp.app() != nil, Auth.auth().currentUser != nil else {
            settings = new
            return
        }
        try await Self.config.setData([
            "isOn": new.isOn, "realPlayersWin": new.realPlayersWin, "fastAnswers": new.fastAnswers
        ])
    }

    static func decode(_ data: [String: Any]) -> DemoSettings {
        let normal = DemoSettings()
        return DemoSettings(isOn: data["isOn"] as? Bool ?? normal.isOn,
                            realPlayersWin: data["realPlayersWin"] as? Bool ?? normal.realPlayersWin,
                            fastAnswers: data["fastAnswers"] as? Bool ?? normal.fastAnswers)
    }

    // MARK: Tournaments

    private func listenToEvents() {
        guard eventsListener == nil else { return }
        eventsListener = Firestore.firestore().collection("tournaments")
            .whereField("hasDemoPlayers", isEqualTo: true)
            .addSnapshotListener { [weak self] result, _ in
                guard let self, let result else { return }
                let found = result.documents.compactMap { FirestoreTournamentService.decode($0.data(), id: $0.documentID) }
                events = Dictionary(uniqueKeysWithValues: found.map { ($0.id, $0) })
            }
    }

    private func stopEvents() {
        eventsListener?.remove()
        eventsListener = nil
        for id in watchers.keys { unwatch(id) }
        events = [:]
        questions = [:]
        sending = []
    }

    private func unwatch(_ id: String) {
        watchers.removeValue(forKey: id)?.cancel()
        snapshots[id] = nil
    }

    // Only events that are about to start or could still be running.
    private func isActive(_ event: Tournament, now: Date) -> Bool {
        event.canEdit && event.startAt.timeIntervalSince(now) < 90 && now.timeIntervalSince(event.startAt) < 2 * 3600
    }

    private func step(uid: String, helperPatience: TimeInterval) {
        let now = ServerClock.now
        for id in watchers.keys where events[id].map({ !isActive($0, now: now) }) ?? true { unwatch(id) }
        for event in events.values where isActive(event, now: now) {
            if watchers[event.id] == nil {
                watchers[event.id] = Task { [weak self, service] in
                    for await latest in service.watch(event) { self?.snapshots[event.id] = latest }
                }
            }
            guard let snapshot = snapshots[event.id] else { continue }
            let state = snapshot.state(at: now)
            guard case .playing(let round) = state.phase else { continue }
            guard let loaded = questions["\(event.id)-\(round)"], !loaded.isEmpty else {
                loadQuestions(for: snapshot.tournament, round: round)
                continue
            }
            let patience = event.hostId == uid ? 0 : helperPatience
            for move in DemoPlayers.moves(in: snapshot, state: state, questions: loaded, settings: settings,
                                          now: now, patience: patience) {
                send(move)
            }
        }
    }

    private func loadQuestions(for event: Tournament, round: Int) {
        let key = "\(event.id)-\(round)"
        guard questions[key] == nil else { return }
        questions[key] = []
        Task {
            let loaded = await service.questions(for: event, round: round)
            // nil means the next step tries again.
            questions[key] = loaded.isEmpty ? nil : loaded
        }
    }

    private func send(_ move: DemoPlayers.Move) {
        let id = move.play.id
        guard sending.insert(id).inserted else { return }
        Task {
            do {
                switch move {
                case .join(let play): try await service.join(play)
                case .answer(let play): try await service.save(play)
                }
            } catch {
                // Another phone was first, or there's no connection. Don't try again straight away.
                try? await Task.sleep(for: .seconds(3))
            }
            sending.remove(id)
        }
    }
}
