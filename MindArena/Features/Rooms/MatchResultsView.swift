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
        // Saves the xp, history and badges, then shows the best badge it unlocked.
        let unlocked = await progress.saveRoomMatch(loaded, room: room)
        // Already saved means nothing new, so keep showing the badge from the first load.
        loaded.newBadge = unlocked?.best ?? result?.newBadge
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
    @State private var isLeaving = false

    // Asks before leaving only while the questions are still running.
    private var isPlaying: Bool { !link.isEnded && path.isEmpty }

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
                        Button("Leave game") { if isPlaying { isLeaving = true } else { dismiss() } }
                    }
                }
                .leaveGameSheet(isPresented: $isLeaving, isActive: isPlaying, title: "Leave the game?",
                                message: LeaveGameSheet.liveRoomMessage(isLive: link.isLive)) { dismiss() }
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
                ButtonLabel(title: "Results", icon: "flag.checkered")
            }
            .buttonStyle(.pressable)
        }
    }
}

// MARK: - Results

struct MatchResultsView: View {
    let model: MatchResultsViewModel
    let onPlayAgain: () -> Void
    @Environment(SessionStore.self) private var session: SessionStore?

    private var myColor: Color { session?.currentUser?.avatarTint ?? Color.ma.primary }

    var body: some View {
        RoomScreen(navigationTitle: "Results", isWide: true) {
            if let result = model.result {
                ResultsHeader(title: MatchOutcome(result.standings) == .draw ? "It's a draw!" : "Results", subtitle: result.quizTitle, standings: result.standings, myColor: myColor)

                LevelUpCard()

                if let badge = result.newBadge { NewBadgeCard(unlock: badge) }

                AdaptiveStack {
                    MetricTile(count: result.points, label: "Points", icon: "star")
                    MetricTile(value: "\(result.correct)/\(result.total)", label: "Correct", icon: "checkmark")
                    MetricTile(count: result.xpEarned, sign: "+", label: "XP", icon: "bolt")
                }
                if let note = result.xpNote { InfoNote(text: note, icon: "bolt") }

                SideBySide {
                    OtherPlaces(standings: result.standings)
                    note(result)
                } trailing: {
                    VStack(spacing: MASpacing.sm) {
                        // A live room is over after one match, so there's nothing to go back to.
                        PrimaryButton(model.isLive ? "Done" : "Play again",
                                      icon: model.isLive ? "checkmark" : "arrow.clockwise", action: onPlayAgain)
                        NavigationLink(value: MatchRoute.answerReview) {
                            ButtonLabel(title: "Review answers", icon: "list.bullet.clipboard", style: .secondary)
                        }
                        .buttonStyle(.pressable)
                    }
                }
            } else {
                LoadingView()
            }
        }
        .navigationBarBackButtonHidden()
        // Always there, also while the results load. Without a connection that can take long.
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Done", action: onPlayAgain) }
        }
        .overlay {
            if let result = model.result { ResultEffect(outcome: MatchOutcome(result.standings)) }
        }
    }

    // Only one Atlas moves, so he stands still here when a new level or badge is celebrated above.
    private func note(_ result: MatchResult) -> some View {
        let isCelebrating = session?.newLevel != nil || result.newBadge != nil
        let (reaction, title): (GameOutcome, String) = switch MatchOutcome(result.standings) {
        case .won: (.won, "You won!")
        case .draw: (.draw, "Well matched!")
        case .lost: (.lost, "So close!")
        }
        return AtlasNote(outcome: reaction, isActive: !isCelebrating, title: title, text: result.strengthTip)
    }
}

// A badge the player just got.
struct NewBadgeCard: View {
    let unlock: BadgeUnlock
    // Only one Atlas moves at a time.
    var showsAtlas = true
    @Environment(SessionStore.self) private var session: SessionStore?

    var body: some View {
        CardView {
            HStack(spacing: MASpacing.md) {
                BadgeIcon(badge: unlock.badge, tier: unlock.tier, size: 52)
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Text("New \(unlock.tier.title.lowercased()) badge")
                        .font(MAFont.caption.weight(.bold))
                        .foregroundStyle(Color.ma.textLink)
                    Text(unlock.badge.title)
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text(unlock.badge.requirement)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
                Spacer(minLength: 0)
                if showsAtlas {
                    AtlasActor(act: session?.newLevel == nil ? .celebrate : nil, actID: 1, size: 84, showsBubble: false)
                }
            }
        }
        .accessibilityElement(children: .combine)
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
                    .foregroundStyle(Color.ma.gold)
                    .accessibilityLabel("Winner")
            }
            Text(standing.isCurrentUser ? "\(standing.name) (you)" : standing.name)
                .font(MAFont.rowTitle)
                .foregroundStyle(Color.ma.textPrimary)
            Spacer()
            Text("\(standing.points.formatted()) points")
                .font(MAFont.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(Color.ma.textMuted)
        }
        .padding(MASpacing.md)
        .cardSurface(selected: standing.isCurrentUser, fill: Color.ma.bgSurface, radius: MARadius.md)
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
            ScreenHeader(title: "Your answers", subtitle: model.room.quizTitle)

            VStack(spacing: MASpacing.md) {
                ForEach(model.review) { item in
                    ReviewCard(item: item) { reporting = item }
                }
            }

            TextLink("Back") { dismiss() }
                .frame(maxWidth: .infinity, minHeight: MASize.hitTarget)
        }
        .sheet(item: $reporting) { item in
            ReportSheet { reason in Task { await send(reason, about: item) } }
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
            message = "Thanks! We'll check it."
        } catch {
            message = "Couldn't send it. Check your connection."
        }
    }
}

// Atlas listens while the player says what's wrong with a question.
private struct ReportSheet: View {
    let onPick: (QuestionReport.Reason) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(spacing: MASpacing.md) {
                AtlasActor(act: .listen, actID: 1, size: 100)
                Text("What's wrong?")
                    .font(MAFont.pageTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(QuestionReport.Reason.allCases) { reason in
                    SecondaryButton(reason.rawValue) {
                        dismiss()
                        onPick(reason)
                    }
                }
                TextLink("Cancel") { dismiss() }
            }
            .padding(MASpacing.page)
            .maReadableWidth()
        }
        .maScreenBackground()
        .presentationDetents([.height(520), .large])
        .presentationCornerRadius(30)
    }
}

// One reviewed question. The coloured top says how it went, with an icon and words.
private struct ReviewCard: View {
    let item: AnswerReviewItem
    let onReport: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Question \(item.number)")
                Spacer()
                Label(statusText, systemImage: statusIcon)
            }
            .font(MAFont.rowTitle)
            .foregroundStyle(statusColor)
            .padding(.horizontal, MASpacing.lg)
            .padding(.vertical, MASpacing.md)
            .background(statusTint)

            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text(item.question)
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                if let chosen = item.chosenIndex, !item.isCorrect {
                    Text("Your answer: \(item.options[chosen])")
                        .font(MAFont.body)
                        .foregroundStyle(Color.ma.textPrimary)
                }
                Text("Correct answer: \(item.options[item.correctIndex])")
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textCorrect)
                Text(item.explanation)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Button("Report", systemImage: "flag", action: onReport)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textLink)
                    .frame(minHeight: MASize.hitTarget)
            }
            .padding(.horizontal, MASpacing.lg)
            .padding(.top, MASpacing.md)
            .padding(.bottom, MASpacing.sm)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardSurface()
        .accessibilityElement(children: .contain)
    }

    private var statusColor: Color {
        if item.chosenIndex == nil { return Color.ma.textWarning }
        return item.isCorrect ? Color.ma.textCorrect : Color.ma.textError
    }

    private var statusTint: Color {
        if item.chosenIndex == nil { return Color.ma.warningTint }
        return item.isCorrect ? Color.ma.correctTint : Color.ma.wrongTint
    }

    private var statusText: String {
        if item.chosenIndex == nil { return "Time's up" }
        return item.isCorrect ? "Correct" : "Wrong"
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
