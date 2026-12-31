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

    // isFriendRoom is true when a player opens their own room, false for a host.
    func create(hostName: String, isFriendRoom: Bool = false) async -> GameRoom? {
        guard settings.isValid else { return nil }
        if isFriendRoom { settings = FriendRoom.allowed(settings) }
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

    // A player's own room is smaller than a host's.
    private var playerLimits: [Int] {
        router.isFriendRoom ? FriendRoom.playerLimits : RoomSettings.playerLimits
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

            QuestionPickerSection(quiz: $model.settings.quiz, quizzes: model.quizzes)
            if !router.isFriendRoom {
                HostRoleSection(hostPlays: $model.settings.hostPlays)
            }

            Section("Room settings") {
                Picker("Player limit", selection: $model.settings.playerLimit) {
                    ForEach(playerLimits, id: \.self) { Text("\($0) players").tag($0) }
                }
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
                Picker("Answer timer", selection: $model.settings.timerSeconds) {
                    ForEach(RoomSettings.timerOptions, id: \.self) { Text("\($0) seconds").tag($0) }
                }
                // How long everyone sees the result before the next question.
                Picker("Show the result for", selection: $model.settings.resultSeconds) {
                    ForEach(RoomSettings.resultOptions, id: \.self) { Text("\($0) seconds").tag($0) }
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
                    if let room = await model.create(hostName: hostName, isFriendRoom: router.isFriendRoom) {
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
                if router.isFriendRoom { model.settings.visibility = .private }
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
