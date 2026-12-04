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
    var settings = RoomSettings()
    private(set) var quizzes: [QuizSummary] = []
    private(set) var isCreating = false
    var errorMessage: String?

    private let service: RoomServiceProtocol

    init(service: RoomServiceProtocol? = nil) {
        self.service = service ?? MockRoomService()
    }

    func load() async {
        guard quizzes.isEmpty else { return }
        quizzes = await service.publishedQuizzes()
        if settings.quiz == nil { settings.quiz = quizzes.first }
    }

    func create(hostName: String) async -> GameRoom? {
        guard settings.isValid else { return nil }
        isCreating = true
        defer { isCreating = false }
        do {
            return try await service.createRoom(settings, hostName: hostName)
        } catch {
            errorMessage = "We couldn't create the room. Please try again."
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

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                ScreenHeader(contextLabel: "Challenge Host · Single match",
                             title: "Create a game room")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: MASpacing.xs, bottom: 0, trailing: 0))
            }

            Section("Room") {
                TextField("Room name", text: $model.settings.name)
                    .foregroundStyle(Color.ma.textPrimary)
                if !model.settings.name.isEmpty && !model.settings.isNameValid {
                    Label("Room names must be 2–30 characters.", systemImage: "exclamationmark.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textError)
                }
                Picker("Published quiz", selection: $model.settings.quiz) {
                    ForEach(model.quizzes) { quiz in
                        Text(quiz.title).tag(Optional(quiz))
                    }
                }
                if let quiz = model.settings.quiz {
                    Text("\(categoryName(quiz.category)) · \(quiz.questionCount) questions · \(quiz.difficulty.title)")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .listRowBackground(Color.ma.bgSurface)

            Section("Room settings") {
                Picker("Player limit", selection: $model.settings.playerLimit) {
                    ForEach(RoomSettings.playerLimits, id: \.self) { Text("\($0) players").tag($0) }
                }
                Picker("Visibility", selection: $model.settings.visibility) {
                    ForEach(RoomVisibility.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.ma.bgSurface)

            Section("Match rules") {
                Picker("Answer timer", selection: $model.settings.timerSeconds) {
                    ForEach(RoomSettings.timerOptions, id: \.self) { Text("\($0) seconds").tag($0) }
                }
                Picker("Start mode", selection: $model.settings.startMode) {
                    ForEach(StartMode.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Shuffle answers", isOn: $model.settings.shuffleAnswers)
                    .tint(Color.ma.primary)
                Toggle("Allow spectators", isOn: $model.settings.allowSpectators)
                    .tint(Color.ma.primary)
            }
            .listRowBackground(Color.ma.bgSurface)

            Section("Room preview") {
                Label("\(model.settings.visibility.title) room", systemImage: model.settings.visibility == .public ? "globe" : "lock")
                Label("Up to \(model.settings.playerLimit) players", systemImage: "person.2")
                Label("\(hostName) hosts", systemImage: "person")
                Text("Share the room code after creating your lobby.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            .listRowBackground(Color.ma.bgHighlight)

            Section {
                PrimaryButton(model.isCreating ? "Creating…" : "Create room & open lobby",
                              icon: "plus.circle",
                              isEnabled: model.settings.isValid && !model.isCreating) {
                    Task {
                        if let room = await model.create(hostName: hostName) {
                            router.replaceTop(with: .lobby(room))
                        }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .foregroundStyle(Color.ma.textPrimary)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .maScreenBackground()
        .navigationTitle("Create room")
        .navigationBarTitleDisplayMode(.inline)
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

    private func categoryName(_ token: CategoryToken) -> String {
        SeedData.categories.first { $0.token == token }?.name ?? token.rawValue.capitalized
    }
}

#Preview("Create room · dark") {
    NavigationStack { HostRoomSettingsView() }
        .environment(HostRouter())
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.challengeHost)
            return store
        }())
        .preferredColorScheme(.dark)
}

#Preview("Create room · light") {
    NavigationStack { HostRoomSettingsView() }
        .environment(HostRouter())
        .environment(SessionStore())
        .preferredColorScheme(.light)
}
