//
//  BotMatchView.swift
//  MindArena
//
//  Created by Mohamed Naeem on 04/12/2026.
//

import SwiftUI

// Screens pushed inside the bot match.
enum BotFlowRoute: Hashable {
    case results
    case review
    case history
}

// The bot match shown full screen: questions → results → review or history.
struct BotFlowView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session
    @State private var model: BotMatchViewModel
    @State private var path: [BotFlowRoute] = []
    @State private var isLeaving = false

    private let setup: BotSetup

    // Not while loading, on an error or after the match.
    private var isPlaying: Bool { model.result == nil && model.question != nil }

    init(setup: BotSetup) {
        self.setup = setup
        _model = State(initialValue: BotMatchViewModel(setup: setup))
    }

    // The answer review screen expects a room, so the practice set is described as one.
    static let practiceRoom = GameRoom(id: "bot-practice", code: "", name: "Atlas practice",
                                       hostName: "Atlas", quizTitle: "Atlas practice", category: .reasoning,
                                       questionCount: 10, timerSeconds: 20, maxPlayers: 2)

    var body: some View {
        NavigationStack(path: $path) {
            BotMatchView(model: model)
                // A new match starts the screen and its timer again.
                .id(ObjectIdentifier(model))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        // Asks first while the match is running.
                        Button("Leave") { if isPlaying { isLeaving = true } else { dismiss() } }
                    }
                }
                .leaveGameSheet(isPresented: $isLeaving, isActive: isPlaying, title: "Leave the match?",
                                message: "This match won't be saved.") { dismiss() }
                .navigationDestination(for: BotFlowRoute.self) { route in
                    switch route {
                    case .results:
                        if let result = model.result {
                            BotResultsView(result: result, saveState: model.saveState, newBadge: model.newBadge,
                                           onRetrySave: { Task { await model.save() } },
                                           path: $path, onPlayAgain: playAgain, onDone: { dismiss() })
                        }
                    case .review:
                        AnswerReviewView(model: MatchResultsViewModel(room: Self.practiceRoom, review: model.review))
                    case .history:
                        BotHistoryView()
                    }
                }
        }
        .onChange(of: model.result) { _, result in
            guard result != nil else { return }
            SoundPlayer.shared.play(.finished)
            path = [.results]
        }
        .onChange(of: model.saveState) { _, state in
            // The service saved the xp, this moves the level card straight away.
            if state == .saved, let result = model.result { session.addXP(result.xpEarned) }
        }
    }

    // The same category and difficulty with new questions.
    private func playAgain() {
        model = BotMatchViewModel(setup: setup)
        path = []
    }
}

struct BotMatchView: View {
    let model: BotMatchViewModel
    @Environment(SessionStore.self) private var session

    // Atlas is orange, so a player who didn't pick a colour is blue here.
    private var playerColor: Color {
        guard let user = session.currentUser, user.has(.sharpThinker), let chosen = user.prefs.avatarColor else { return Color.ma.reasoning }
        return chosen.color
    }

    private var playerName: String {
        let full = session.currentUser?.displayName ?? SeedData.player.displayName
        return full.split(separator: " ").first.map(String.init) ?? full
    }

    // How far the answer reveal is. Next shows once it's done.
    @State private var reveal = RevealState()
    // The question Next was tapped on, so more taps during the change do nothing.
    @State private var movedOnFrom: String?

    var body: some View {
        ScrollViewReader { proxy in
            matchContent
                .modifier(AnswerMoments(phase: model.phase, selected: model.selected,
                                        correctIndex: model.question?.correctIndex, scroll: proxy))
        }
    }

    private var matchContent: some View {
        RoomScreen(navigationTitle: "Atlas", spacing: MASpacing.md) {
            VersusHeader(playerName: playerName, playerColor: playerColor, model: model)
                .id(AnswerMoments.topID)

            if let question = model.question {
                QuestionStage(question: question, label: "Question \(model.index + 1) of \(model.totalQuestions) · \(categoryName)",
                              phase: model.phase, selected: model.selected, reveal: $reveal,
                              onTap: { model.tap($0) }) { atlasPick(question) }
            } else if model.isLoading {
                LoadingView()
            } else {
                EmptyStateView(icon: "questionmark.folder", title: "No \(categoryName) questions",
                               message: "Check your connection, or pick another category.")
                PrimaryButton("Try again", icon: "arrow.clockwise") { Task { await model.prepare() } }
            }
        }
        .navigationBarBackButtonHidden()
        // Always visible at the bottom. Only the player's tap moves on.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let question = model.question, model.result == nil {
                bottomBar(question)
            }
        }
        .task { await model.run() }
    }

    private var categoryName: String {
        SeedData.categories.first { $0.token == model.setup.category }?.name ?? ""
    }

    private func bottomBar(_ question: LiveQuestion) -> some View {
        QuestionBottomBar(isRevealed: reveal.stage(for: question.id) == .done) {
            VStack(spacing: MASpacing.xs) {
                Text(model.atlasAnswered ? "Atlas answered!" : "Atlas is thinking…")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(model.atlasAnswered ? Color.ma.textWarning : Color.ma.textMuted)
                AnswerHint(hasPick: model.selected != nil)
            }
        } revealed: {
            PrimaryButton(model.isLastQuestion ? "Results" : "Next", icon: "arrow.right",
                          isEnabled: movedOnFrom != question.id) {
                guard movedOnFrom != question.id else { return }
                movedOnFrom = question.id
                Task { await model.nextQuestion() }
            }
        }
    }

    // What Atlas chose, with the answer's text because his tile may have faded away.
    @ViewBuilder
    private func atlasPick(_ question: LiveQuestion) -> some View {
        if let plan = model.atlasPlan, model.atlasAnswered, question.options.indices.contains(plan.choice) {
            HStack(spacing: MASpacing.sm) {
                AtlasHead(pose: AtlasPose(face: plan.isCorrect ? .happy : .defeated))
                    .frame(width: 200, height: 200)
                    .scaleEffect(26 / 200)
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
                Text("Atlas picked \(LiveQuestion.letters[plan.choice]), \(question.options[plan.choice]), in \(Int(plan.seconds.rounded()))s · \(plan.isCorrect ? "correct" : "wrong")")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

// The player and Atlas with their scores, and the timer between them.
// Each character fills its panel and reacts to its own result once the answer shows.
private struct VersusHeader: View {
    let playerName: String
    let playerColor: Color
    let model: BotMatchViewModel

    @ReducedMotion private var reduceMotion
    // "Harder!" or "Easier" for a moment after the level changes.
    @State private var change: LevelChange?
    @State private var changeID = 0
    @State private var jumps = 0

    enum LevelChange { case harder, easier }

    // Space the ring timer takes from the inner side of each panel.
    private static let ringClearance: CGFloat = 54
    private static let characterHeight: CGFloat = 90

    private var isRevealed: Bool { model.phase != .choosing }

    private var meter: DifficultyMeter { DifficultyMeter(model.adaptive, justRaised: change == .harder) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Not shown, to save space. VoiceOver still reads it as the screen's heading.
            Color.clear
                .frame(height: 1)
                .accessibilityElement()
                .accessibilityLabel("\(playerName) vs. Atlas")
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: MASpacing.md) {
                panel(score: model.playerScore, name: "You", isLeading: true) {
                    StreakDots(meter: meter)
                } character: {
                    PlayerBlob(color: playerColor, size: 66, height: Self.characterHeight - 4, mood: playerMood)
                        .keyframeAnimator(initialValue: CGFloat.zero, trigger: jumps) { view, y in
                            view.offset(y: y)
                        } keyframes: { _ in
                            KeyframeTrack {
                                SpringKeyframe(-14, duration: 0.18)
                                SpringKeyframe(0, duration: 0.3)
                            }
                        }
                }
                panel(score: model.atlasScore, name: "Atlas", isLeading: false) {
                    DifficultyBadge(meter: meter, change: change)
                } character: {
                    AtlasFigure(pose: atlasPose, size: Self.characterHeight)
                        .motion(.spring(duration: 0.35, bounce: 0.3), value: atlasPose)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(atlasMood.label)
                }
            }
            .overlay {
                RingTimer(secondsLeft: model.timeLeft, total: model.setup.timerSeconds, size: 92, isStopped: isRevealed)
                    .padding(5)
                    .background(Color.ma.bgSurface, in: Circle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .headerBlock()
        .onChange(of: model.level) { old, new in
            change = DifficultyMeter.rank(of: new) > DifficultyMeter.rank(of: old) ? .harder : .easier
            changeID += 1
            let id = changeID
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                // A newer change keeps its own 1.5 seconds.
                if changeID == id { withAnimation(.easeOut(duration: 0.25)) { change = nil } }
            }
        }
        .onChange(of: model.phase) { _, phase in
            if case .locked(let choice, _) = phase, choice == model.question?.correctIndex, !reduceMotion { jumps += 1 }
        }
    }

    // MARK: Moods

    private var playerMood: PlayerBlob.Mood {
        switch model.phase {
        case .choosing: .neutral
        case .locked(let choice, _): choice == model.question?.correctIndex ? .happy : .sad
        case .timedOut: .sad
        }
    }

    // Atlas only shows his own result once the answer is shown.
    private var atlasMood: BotMood {
        guard isRevealed || model.result != nil else { return model.atlasAnswered ? .neutral : .thinking }
        return model.mood
    }

    // A small body movement for each mood, made from the existing pose options.
    private var atlasPose: AtlasPose {
        var pose = AtlasPose(face: atlasMood.face)
        if let change {
            pose.face = change == .harder ? .surprised : .kind
        }
        guard !reduceMotion else { return pose }
        if let change {
            pose.leftArm = change == .harder ? 70 : 30
            pose.rightArm = change == .harder ? 70 : 30
            pose.antennaLift = change == .harder ? 6 : 0
            return pose
        }
        switch atlasMood {
        case .thinking:
            pose.headTilt = 8
            pose.look = CGSize(width: 0.6, height: -0.5)
            pose.rightArm = 45
        case .happy:
            pose.leftArm = 150
            pose.rightArm = 150
            pose.antennaLift = 4
        case .defeated:
            pose.headTilt = -8
            pose.headDrop = 3
            pose.look = CGSize(width: 0, height: 0.6)
            pose.leftArm = 4
            pose.rightArm = 4
        case .neutral:
            break
        }
        return pose
    }

    // MARK: Panels

    // Score and name in the top outer corner, the character standing on the bottom edge.
    // The inner side keeps clear of the ring timer.
    private func panel(score: Int, name: String, isLeading: Bool, @ViewBuilder badge: () -> some View,
                       @ViewBuilder character: () -> some View) -> some View {
        let alignment: HorizontalAlignment = isLeading ? .leading : .trailing
        return VStack(alignment: alignment, spacing: MASpacing.xs) {
            Text(score.formatted())
                .font(MAFont.section)
                .monospacedDigit()
                .foregroundStyle(Color.ma.textPrimary)
                .contentTransition(.numericText())
                .motion(.spring(duration: 0.4), value: score)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: MASpacing.xs) { nameText(name); badge() }
                VStack(alignment: alignment, spacing: 2) { nameText(name); badge() }
            }
            Spacer(minLength: MASpacing.xs)
            character()
                .frame(maxWidth: .infinity)
        }
        .padding(.top, MASpacing.sm)
        .padding(isLeading ? .leading : .trailing, MASpacing.md)
        .padding(isLeading ? .trailing : .leading, Self.ringClearance)
        .frame(maxWidth: .infinity, minHeight: 150, alignment: Alignment(horizontal: alignment, vertical: .top))
        .background(Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func nameText(_ name: String) -> some View {
        Text(name)
            .font(MAFont.caption)
            .foregroundStyle(Color.ma.textMuted)
    }
}

// Three rising bars and the level's name, next to Atlas's name.
private struct DifficultyBadge: View {
    let meter: DifficultyMeter
    let change: VersusHeader.LevelChange?

    var body: some View {
        HStack(spacing: 3) {
            HStack(alignment: .bottom, spacing: 2) {
                ForEach(1...3, id: \.self) { bar in
                    Capsule()
                        .fill(bar <= meter.bars ? Color.ma.primary : Color.ma.edge)
                        .frame(width: 4, height: 4 + CGFloat(bar) * 3)
                }
            }
            .motion(.spring(duration: 0.4, bounce: 0.4), value: meter.bars)
            Text(meter.levelTitle)
                .font(MAFont.contextLabel)
                .foregroundStyle(Color.ma.textPrimary)
        }
        .overlay(alignment: .top) {
            // Tiny and short, no pop-up.
            if let change {
                Text(change == .harder ? "Harder!" : "Easier")
                    .font(MAFont.contextLabel.weight(.heavy))
                    .foregroundStyle(change == .harder ? Color.ma.textWarning : Color.ma.textCorrect)
                    .fixedSize()
                    .offset(y: 14)
                    .transition(.opacity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(meter.accessibilityText)
    }
}

// Right answers in a row next to the player's name. One miss turns the first dot orange.
private struct StreakDots: View {
    let meter: DifficultyMeter

    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<DifficultyMeter.dotCount, id: \.self) { dot in
                Circle()
                    .fill(color(dot))
                    .frame(width: 7, height: 7)
            }
        }
        .motion(.spring(duration: 0.3, bounce: 0.4), value: meter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(meter.accessibilityText)
    }

    private func color(_ dot: Int) -> Color {
        if dot < meter.filledDots { return Color.ma.correct }
        if dot == 0 && meter.isWarning { return Color.ma.textWarning }
        return Color.ma.edge
    }
}

#Preview("Bot match · dark") {
    BotFlowView(setup: BotSetup())
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}
