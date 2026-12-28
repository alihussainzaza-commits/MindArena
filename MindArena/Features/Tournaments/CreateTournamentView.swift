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
    var errorMessage: String?
    let editing: Tournament?
    private var hasLoaded = false

    private let roomService: RoomServiceProtocol
    private let service: TournamentServiceProtocol

    init(editing: Tournament? = nil,
         roomService: RoomServiceProtocol? = nil,
         service: TournamentServiceProtocol? = nil) {
        self.editing = editing
        self.roomService = roomService ?? FirestoreRoomService()
        self.service = service ?? FirestoreTournamentService()
        settings.quiz = .randomMix(.reasoning)
    }

    // Live rule summary, e.g. "32 players → 5 knockout rounds".
    var ruleSummary: String {
        let rounds = BracketBuilder.rounds(for: settings.playerLimit)
        return "\(settings.playerLimit) players → \(rounds) knockout rounds. It starts by itself at the date and time you choose, and each round starts when the last one is over."
    }

    func load() async {
        guard !hasLoaded else { return }
        hasLoaded = true
        quizzes = await roomService.publishedQuizzes()
        if let editing {
            let quiz = QuizSummary.isRandomMix(editing.quizId)
                ? .randomMix(editing.category, count: editing.questionsPerRound)
                : quizzes.first { $0.id == editing.quizId || $0.title == editing.quizTitle }
            settings = TournamentSettings(from: editing, quiz: quiz)
        }
    }

    func publish(hostName: String) async -> Tournament? {
        guard settings.isValid else { return nil }
        isPublishing = true
        defer { isPublishing = false }
        do {
            // Editing keeps the same event and its registrations.
            if let editing { return try await service.update(editing, with: settings) }
            return try await service.publish(settings, hostName: hostName)
        } catch let error as TournamentError {
            errorMessage = error.errorDescription
        } catch {
            errorMessage = "The tournament couldn't be saved. Check your connection and try again."
        }
        return nil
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
            }
            .listRowBackground(Color.ma.bgSurface)

            QuestionPickerSection(quiz: $model.settings.quiz, quizzes: model.quizzes)
            // Changed later with a button on the event page.
            if model.editing == nil { HostRoleSection(hostPlays: $model.settings.hostPlays) }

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
                if let quiz = model.settings.quiz {
                    LabeledContent("Longest round", value: "\(TournamentSchedule(questions: quiz.questionCount, timerSeconds: model.settings.timerSeconds).roundMinutes) min")
                }
                DatePicker("Start date and time", selection: $model.settings.startAt, in: Date.now...)
                if model.settings.quiz?.isRandomMix == false {
                    Toggle("Shuffle answers", isOn: $model.settings.shuffleAnswers)
                        .tint(Color.ma.primary)
                }
            }
            .listRowBackground(Color.ma.bgSurface)

            Section {
                Label(model.ruleSummary, systemImage: "trophy")
                    .font(MAFont.caption)
            }
            .listRowBackground(Color.ma.bgHighlight)
        }
        .foregroundStyle(Color.ma.textPrimary)
        .scrollContentBackground(.hidden)
        // Always in reach, without scrolling to the end of the form.
        .safeAreaInset(edge: .bottom) {
            PrimaryButton(buttonTitle, icon: "paperplane",
                          isEnabled: model.settings.isValid && !model.isPublishing) {
                Task {
                    if let tournament = await model.publish(hostName: hostName) {
                        router.replaceTop(with: .event(tournament))
                    }
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.sm)
            .background(Color.ma.bgBase)
        }
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .maScreenBackground()
        .navigationTitle(model.editing == nil ? "Create" : "Edit event")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if model.editing == nil && model.settings.name.isEmpty {
                model.settings.name = String("\(hostName)'s cup".prefix(30))
            }
        }
        .task { await model.load() }
        .alert("Couldn't save", isPresented: Binding(
            get: { model.errorMessage != nil },
            set: { if !$0 { model.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(model.errorMessage ?? "")
        }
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
