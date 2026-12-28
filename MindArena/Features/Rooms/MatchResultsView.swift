//
//  MatchResultsView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Loads the result and answer review for a finished match.
@MainActor
@Observable
final class MatchResultsViewModel {
    let room: GameRoom
    private(set) var result: MatchResult?
    private(set) var review: [AnswerReviewItem] = []

    private let service: RoomServiceProtocol
    private let progress: ProgressServiceProtocol

    init(room: GameRoom, review: [AnswerReviewItem] = [], service: RoomServiceProtocol? = nil,
         progress: ProgressServiceProtocol? = nil) {
        self.room = room
        self.review = review
        self.service = service ?? FirestoreRoomService()
        self.progress = progress ?? FirestoreProgressService()
    }

    var isLive: Bool { service.syncsLive }

    // Returns the xp saved by this load, 0 if the match was already saved before.
    @discardableResult
    func load() async -> Int {
        var loaded = await service.result(for: room)
        // Saves the xp, history and badges, then shows the first badge it unlocked.
        let unlocked = await progress.saveRoomMatch(loaded, room: room)
        if let first = unlocked?.first {
            loaded.badgeTitle = first.badge.title
            loaded.badgeDetail = first.badge.requirement
        } else {
            // Already saved, so keep showing the badge from the first load.
            loaded.badgeTitle = result?.badgeTitle
            loaded.badgeDetail = result?.badgeDetail
        }
        result = loaded
        review = await service.answerReview(for: room)
        return unlocked == nil ? 0 : loaded.xpEarned
    }
}

// Screens pushed inside the match flow.
enum MatchRoute: Hashable {
    case results
    case answerReview
}

// The match shown full screen from the lobby: live question → results → answer review.
// Closing it returns to the lobby, which is also what "Play again" does.
struct MatchFlowView: View {
    let room: GameRoom
    @Environment(\.dismiss) private var dismiss
    // Optional so the previews work without a signed-in session.
    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var model: MatchResultsViewModel
    @State private var link: RoomMatchLink
    @State private var path: [MatchRoute] = []

    init(room: GameRoom, playerID: String = "") {
        self.room = room
        _model = State(initialValue: MatchResultsViewModel(room: room))
        _link = State(initialValue: RoomMatchLink(room: room, playerID: playerID))
    }

    var body: some View {
        NavigationStack(path: $path) {
            LiveMatchView(room: room, link: link)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Leave game") { dismiss() }
                    }
                }
                .navigationDestination(for: MatchRoute.self) { route in
                    switch route {
                    case .results:
                        // Loaded here so the scores include the last question.
                        MatchResultsView(model: model) { dismiss() }
                            .task {
                                let isFirstTime = model.result == nil
                                let xpSaved = await model.load()
                                if isFirstTime { SoundPlayer.shared.play(.finished) }
                                // The service saved the xp, this moves the level card straight away.
                                session?.addXP(xpSaved)
                            }
                    case .answerReview:
                        AnswerReviewView(model: model)
                    }
                }
        }
        // Saves the match when it ends, even if the player never opens the results.
        .onChange(of: link.isEnded) { _, isEnded in
            guard isEnded, link.isLive, !link.room.removedIDs.contains(link.playerID) else { return }
            Task {
                session?.addXP(await model.load())
                // A moment to see the last answer, then the results open.
                try? await Task.sleep(for: .seconds(1.5))
                if path.isEmpty { path = [.results] }
            }
        }
    }
}

// The questions of the match, then on to the results.
struct LiveMatchView: View {
    let room: GameRoom
    var link: RoomMatchLink?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TimedQuestionView(room: room, link: link, onLeave: { dismiss() }) {
            NavigationLink(value: MatchRoute.results) {
                ButtonLabel(title: "Continue to match summary", icon: "flag.checkered")
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Results

struct MatchResultsView: View {
    let model: MatchResultsViewModel
    let onPlayAgain: () -> Void

    var body: some View {
        RoomScreen(navigationTitle: "Results", isWide: true) {
            ScreenHeader(contextLabel: "Player · \(model.room.quizTitle) results",
                         title: "Your match results")

            LevelUpCard()

            if let result = model.result {
                AdaptiveStack {
                    MetricTile(value: result.points.formatted(), label: "Points", icon: "star")
                    MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct", icon: "checkmark")
                    MetricTile(value: "+\(result.xpEarned)", label: "XP earned", icon: "bolt")
                }

                if let badge = result.badgeTitle {
                    CardView(fill: Color.ma.bgSelected) {
                        HStack(alignment: .top, spacing: MASpacing.md) {
                            Image(systemName: "medal.fill")
                                .font(.title2)
                                .foregroundStyle(Color.ma.highlight)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: MASpacing.xs) {
                                Text("Achievement unlocked: \(badge)")
                                    .font(MAFont.rowTitle)
                                    .foregroundStyle(Color.ma.textPrimary)
                                if let detail = result.badgeDetail {
                                    Text(detail)
                                        .font(MAFont.caption)
                                        .foregroundStyle(Color.ma.textMuted)
                                }
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }

                SideBySide {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        RoomSectionHeader(title: "Final standings")
                        VStack(spacing: MASpacing.sm) {
                            ForEach(result.standings) { standing in
                                StandingRow(standing: standing)
                            }
                        }
                    }
                } trailing: {
                    InfoNote(text: result.strengthTip, icon: "lightbulb")

                    VStack(spacing: MASpacing.sm) {
                        // A live room is over after one match, so there's nothing to go back to.
                        PrimaryButton(model.isLive ? "Done" : "Play again",
                                      icon: model.isLive ? "checkmark" : "arrow.clockwise", action: onPlayAgain)
                        NavigationLink(value: MatchRoute.answerReview) {
                            ButtonLabel(title: "Review answers", icon: "list.bullet.clipboard", style: .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                ProgressView("Loading results…")
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationBarBackButtonHidden()
    }
}

// One place in the final standings. The current user's row is highlighted and labelled "(you)".
struct StandingRow: View {
    let standing: MatchStanding

    var body: some View {
        HStack(spacing: MASpacing.md) {
            Text("\(standing.place)")
                .font(MAFont.section.monospacedDigit())
                .foregroundStyle(standing.place == 1 ? Color.ma.highlight : Color.ma.textMuted)
                .frame(width: 24)
            if standing.place == 1 {
                Image(systemName: "crown.fill")
                    .foregroundStyle(Color.ma.general)
                    .accessibilityLabel("Winner")
            }
            Text(standing.isCurrentUser ? "\(standing.name) (you)" : standing.name)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Spacer()
            Text("\(standing.points.formatted()) pts")
                .font(MAFont.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .background(standing.isCurrentUser ? Color.ma.bgSelected : Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(standing.isCurrentUser ? Color.ma.primary : Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Place \(standing.place), \(standing.name)\(standing.isCurrentUser ? ", you" : ""), \(standing.points) points")
    }
}

// MARK: - Answer review

struct AnswerReviewView: View {
    let model: MatchResultsViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var reporting: AnswerReviewItem?
    @State private var message: String?

    var body: some View {
        RoomScreen(navigationTitle: "Answer review") {
            ScreenHeader(contextLabel: "Player · Answer review",
                         title: "Learn from every round",
                         subtitle: "\(model.room.quizTitle) · Review the correct answers and explanations.")

            VStack(spacing: MASpacing.md) {
                ForEach(model.review) { item in
                    ReviewCard(item: item) { reporting = item }
                }
            }

            InfoNote(text: "Review is for learning. It does not change your saved result.")

            TextLink("Back to results") { dismiss() }
                .frame(maxWidth: .infinity, minHeight: MASize.hitTarget)
        }
        .confirmationDialog("What's wrong with this question?", isPresented: Binding(
            get: { reporting != nil },
            set: { if !$0 { reporting = nil } }
        ), titleVisibility: .visible, presenting: reporting) { item in
            ForEach(QuestionReport.Reason.allCases) { reason in
                Button(reason.rawValue) { Task { await send(reason, about: item) } }
            }
        }
        .alert(message ?? "", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        }
    }

    private func send(_ reason: QuestionReport.Reason, about item: AnswerReviewItem) async {
        let report = QuestionReport(id: UUID().uuidString, question: item.question,
                                    answer: item.options[item.correctIndex], quizTitle: model.room.quizTitle,
                                    reason: reason.rawValue,
                                    reporterName: session?.currentUser?.displayName ?? "Player", date: .now)
        do {
            try await FirestoreReviewService().report(report)
            message = "Thanks! An admin will check this question."
        } catch {
            message = "The report couldn't be sent. Check your connection and try again."
        }
    }
}

// One reviewed question: your answer and the correct one, each with an icon and text.
private struct ReviewCard: View {
    let item: AnswerReviewItem
    let onReport: () -> Void

    var body: some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                HStack {
                    Text("Question \(item.number)")
                        .font(MAFont.contextLabel)
                        .textCase(.uppercase)
                        .foregroundStyle(Color.ma.textMuted)
                    Spacer()
                    Label(statusText, systemImage: statusIcon)
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(item.isCorrect ? Color.ma.textCorrect : Color.ma.textError)
                }
                Text(item.question)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                if let chosen = item.chosenIndex, !item.isCorrect {
                    Text("Your answer: \(item.options[chosen])")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
                Text("Correct answer: \(item.options[item.correctIndex])")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                Text(item.explanation)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Button("Report a problem", systemImage: "flag", action: onReport)
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textLink)
                    .frame(minHeight: MASize.hitTarget)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var statusText: String {
        if item.chosenIndex == nil { return "Time ran out" }
        return item.isCorrect ? "Correct" : "Incorrect"
    }

    private var statusIcon: String {
        if item.chosenIndex == nil { return "clock.badge.xmark" }
        return item.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill"
    }
}

#Preview("Match flow · dark") {
    MatchFlowView(room: SeedData.rooms[0])
        .preferredColorScheme(.dark)
}

#Preview("Results · light") {
    NavigationStack {
        MatchResultsView(model: {
            let model = MatchResultsViewModel(room: SeedData.rooms[0])
            Task { await model.load() }
            return model
        }()) {}
    }
    .preferredColorScheme(.light)
}

#Preview("Answer review · dark") {
    NavigationStack {
        AnswerReviewView(model: {
            let model = MatchResultsViewModel(room: SeedData.rooms[0])
            Task { await model.load() }
            return model
        }())
    }
    .preferredColorScheme(.dark)
}
