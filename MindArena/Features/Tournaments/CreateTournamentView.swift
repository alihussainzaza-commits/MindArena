//
//  CreateTournamentView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Holds the tournament setup form, for a new event or editing an existing one.
@MainActor
@Observable
final class CreateTournamentViewModel {
    var settings = TournamentSettings()
    private(set) var quizzes: [QuizSummary] = []
    private(set) var isPublishing = false
    let editing: Tournament?

    private let roomService: RoomServiceProtocol
    private let service: TournamentServiceProtocol

    init(editing: Tournament? = nil,
         roomService: RoomServiceProtocol? = nil,
         service: TournamentServiceProtocol? = nil) {
        self.editing = editing
        self.roomService = roomService ?? MockRoomService()
        self.service = service ?? MockTournamentService()
    }

    // Live rule summary, e.g. "32 players → 5 knockout rounds".
    var ruleSummary: String {
        let rounds = BracketBuilder.rounds(for: settings.playerLimit)
        return "\(settings.playerLimit) players → \(rounds) knockout rounds. For a single match, select Game room above."
    }

    func load() async {
        guard quizzes.isEmpty else { return }
        quizzes = await roomService.publishedQuizzes()
        if let editing {
            settings = TournamentSettings(from: editing, quiz: quizzes.first { $0.title == editing.quizTitle })
        } else if settings.quiz == nil {
            settings.quiz = quizzes.first
        }
    }

    func publish(hostName: String) async -> Tournament? {
        guard settings.isValid else { return nil }
        isPublishing = true
        defer { isPublishing = false }
        guard var tournament = try? await service.publish(settings, hostName: hostName) else { return nil }
        // Editing keeps the same event and its registrations.
        if let editing {
            tournament = Tournament(id: editing.id, name: tournament.name, hostName: editing.hostName,
                                    quizTitle: tournament.quizTitle, category: tournament.category,
                                    maxPlayers: tournament.maxPlayers, registeredCount: editing.registeredCount,
                                    timerSeconds: tournament.timerSeconds, startAt: tournament.startAt,
                                    visibility: tournament.visibility, status: editing.status,
                                    shuffleAnswers: tournament.shuffleAnswers,
                                    allowSpectators: tournament.allowSpectators)
        }
        return tournament
    }
}

struct CreateTournamentView: View {
    @Environment(SessionStore.self) private var session
    @Environment(HostRouter.self) private var router
    @State private var model: CreateTournamentViewModel

    init(editing: Tournament? = nil) {
        _model = State(initialValue: CreateTournamentViewModel(editing: editing))
    }

    private var hostName: String {
        let full = session.currentUser?.displayName ?? SeedData.challengeHost.displayName
        return full.split(separator: " ").first.map(String.init) ?? full
    }

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Event") {
                TextField("Event name", text: $model.settings.name)
                if !model.settings.name.isEmpty && !model.settings.isNameValid {
                    Label("Event names must be 2–30 characters.", systemImage: "exclamationmark.circle")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textError)
                }
                Picker("Published quiz", selection: $model.settings.quiz) {
                    ForEach(model.quizzes) { quiz in
                        Text(quiz.title).tag(Optional(quiz))
                    }
                }
            }
            .listRowBackground(Color.ma.bgSurface)

            Section("Capacity and privacy") {
                Picker("Player limit", selection: $model.settings.playerLimit) {
                    ForEach(TournamentSettings.playerLimits, id: \.self) { Text("\($0) players").tag($0) }
                }
                Picker("Room visibility", selection: $model.settings.visibility) {
                    ForEach(RoomVisibility.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }
            .listRowBackground(Color.ma.bgSurface)

            Section("Game rules") {
                LabeledContent("Format", value: "Knockout")
                Picker("Answer timer", selection: $model.settings.timerSeconds) {
                    ForEach(RoomSettings.timerOptions, id: \.self) { Text("\($0) seconds").tag($0) }
                }
                DatePicker("Start date and time", selection: $model.settings.startAt, in: Date.now...)
                Toggle("Shuffle answers", isOn: $model.settings.shuffleAnswers)
                    .tint(Color.ma.primary)
                Toggle("Allow spectators", isOn: $model.settings.allowSpectators)
                    .tint(Color.ma.primary)
            }
            .listRowBackground(Color.ma.bgSurface)

            Section {
                Label(model.ruleSummary, systemImage: "trophy")
                    .font(MAFont.caption)
            }
            .listRowBackground(Color.ma.bgHighlight)

            Section {
                PrimaryButton(buttonTitle, icon: "paperplane",
                              isEnabled: model.settings.isValid && !model.isPublishing) {
                    Task {
                        if let tournament = await model.publish(hostName: hostName) {
                            router.replaceTop(with: .event(tournament))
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
        .navigationTitle(model.editing == nil ? "Create" : "Edit event")
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load() }
    }

    private var buttonTitle: String {
        if model.isPublishing { return "Publishing…" }
        return model.editing == nil ? "Publish tournament" : "Save changes"
    }
}

#Preview("Create tournament · dark") {
    NavigationStack { CreateTournamentView() }
        .environment(HostRouter())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
