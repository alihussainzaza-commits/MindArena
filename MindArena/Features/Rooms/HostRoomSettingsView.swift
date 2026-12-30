//
//  HostRoomSettingsView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Holds the room settings form and creates the room.
@MainActor
@Observable
final class HostRoomSettingsViewModel {
    var settings: RoomSettings = {
        var settings = RoomSettings()
        settings.quiz = .randomMix(.reasoning)
        return settings
    }()
    private(set) var quizzes: [QuizSummary] = []
    private(set) var isCreating = false
    var errorMessage: String?

    private let service: RoomServiceProtocol

    init(service: RoomServiceProtocol? = nil) {
        self.service = service ?? FirestoreRoomService()
    }

    func load() async {
        guard quizzes.isEmpty else { return }
        quizzes = await service.publishedQuizzes()
    }

    // friendLevel is the player's level when it's a friend room, nil for a host.
    func create(hostName: String, friendLevel: Int? = nil) async -> GameRoom? {
        guard settings.isValid else { return nil }
        if let friendLevel {
            guard let allowed = FriendRoom.allowed(settings, atLevel: friendLevel) else {
                errorMessage = "Your own rooms unlock at level \(LevelReward.quickLearner.level)."
                return nil
            }
            settings = allowed
        }
        isCreating = true
        defer { isCreating = false }
        do {
            return try await service.createRoom(settings, hostName: hostName)
        } catch {
            errorMessage = "Couldn't create the room. Try again."
            return nil
        }
    }
}

struct HostRoomSettingsView: View {
    @Environment(SessionStore.self) private var session
    @Environment(HostRouter.self) private var router
    @State private var model = HostRoomSettingsViewModel()

    // First name only, like "Maya hosts".
    private var hostName: String {
        let full = session.currentUser?.displayName ?? SeedData.challengeHost.displayName
        return full.split(separator: " ").first.map(String.init) ?? full
    }

    // nil for a host, who can use every setting.
    private var friendLevel: Int? {
        router.isFriendRoom ? (session.currentUser?.level ?? 1) : nil
    }
    private var hasAllRules: Bool {
        guard let friendLevel else { return true }
        return LevelReward.arenaStrategist.isUnlocked(atLevel: friendLevel)
    }
    private var playerLimits: [Int] {
        guard let friendLevel else { return RoomSettings.playerLimits }
        return FriendRoom.playerLimits(atLevel: friendLevel)
    }

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Room") {
                TextField("Room name", text: $model.settings.name)
                    .foregroundStyle(Color.ma.textPrimary)
                if !model.settings.name.isEmpty && !model.settings.isNameValid {
                    Label("Room names must be 2–30 characters.", systemImage: "exclamationmark.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textError)
                }
            }
            .listRowBackground(Color.ma.bgSurface)

            QuestionPickerSection(quiz: $model.settings.quiz, quizzes: hasAllRules ? model.quizzes : [])
            if friendLevel == nil {
                HostRoleSection(hostPlays: $model.settings.hostPlays)
            }

            Section("Room settings") {
                Picker("Player limit", selection: $model.settings.playerLimit) {
                    ForEach(playerLimits, id: \.self) { Text("\($0) players").tag($0) }
                }
                if friendLevel != nil, playerLimits.last != 8 { lockedNote(.puzzleBreaker) }
                Picker("Visibility", selection: $model.settings.visibility) {
                    ForEach(RoomVisibility.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                note(model.settings.visibility == .private
                     ? "Invite only: players need your code. Gives \(XPEngine.privateRoomPercent)% XP."
                     : "Anyone can find it and join. Gives full XP.")
            }
            .listRowBackground(Color.ma.bgSurface)

            Section("Match rules") {
                if hasAllRules {
                    Picker("Answer timer", selection: $model.settings.timerSeconds) {
                        ForEach(RoomSettings.timerOptions, id: \.self) { Text("\($0) seconds").tag($0) }
                    }
                } else {
                    LabeledContent("Answer timer", value: "\(model.settings.timerSeconds) seconds")
                    lockedNote(.arenaStrategist)
                }
                Picker("Start mode", selection: $model.settings.startMode) {
                    ForEach(StartMode.allCases) { Text($0.title).tag($0) }
                }
                // The answers of a random mix are always shuffled.
                if model.settings.quiz?.isRandomMix == false {
                    Toggle("Shuffle answers", isOn: $model.settings.shuffleAnswers)
                        .tint(Color.ma.primary)
                }
            }
            .listRowBackground(Color.ma.bgSurface)
        }
        .foregroundStyle(Color.ma.textPrimary)
        .scrollContentBackground(.hidden)
        // Always in reach, without scrolling to the end of the form.
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(model.isCreating ? "Creating…" : "Create room",
                          icon: "plus.circle",
                          isEnabled: model.settings.isValid && !model.isCreating) {
                Task {
                    if let room = await model.create(hostName: hostName, friendLevel: friendLevel) {
                        router.replaceTop(with: .lobby(room))
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.sm)
            .background(Color.ma.bgBase)
        }
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .onAppear {
            // A ready name saves typing, it can still be changed.
            if model.settings.name.isEmpty {
                model.settings.name = String("\(hostName)'s game".prefix(30))
                // A player's own room starts as invite only, they can open it to everyone.
                if friendLevel != nil { model.settings.visibility = .private }
            }
        }
        .task { await model.load() }
        .alert("Something went wrong", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)
    }

    private func lockedNote(_ reward: LevelReward) -> some View {
        Label("Level \(reward.level): \(reward.unlockDetail)", systemImage: "lock.fill")
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)
    }
}

#Preview("Create room · dark") {
    NavigationStack { CreateChallengeView(kind: .room) }
        .environment(HostRouter())
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.challengeHost)
            return store
        }())
        .preferredColorScheme(.dark)
}

#Preview("Create room · light") {
    NavigationStack { CreateChallengeView(kind: .room) }
        .environment(HostRouter())
        .environment(SessionStore())
        .preferredColorScheme(.light)
}
