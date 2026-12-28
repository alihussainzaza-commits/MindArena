//
//  QuizModels.swift
//  MindArena
//
//  Created by Hamza Rasheed on 04/12/2026.
//

import Foundation

// Where a quiz is in the creator's workflow.
enum QuizStatus: String, Codable, CaseIterable {
    case draft, inReview, published, returned

    var title: String {
        switch self {
        case .draft: "Draft"
        case .inReview: "Awaiting admin"
        case .published: "Approved"
        case .returned: "Returned"
        }
    }

    var icon: String {
        switch self {
        case .draft: "pencil"
        case .inReview: "hourglass"
        case .published: "checkmark.seal"
        case .returned: "arrow.uturn.backward"
        }
    }

    // draft → inReview → published, or back to the creator as returned.
    // Only drafts and returned quizzes can be changed.
    var canEdit: Bool { self == .draft || self == .returned }

    // Why the editor is read-only, shown at the top of the form.
    var lockedReason: String? {
        switch self {
        case .inReview: "This quiz is waiting for admin review. You can edit it again once the admin decides."
        case .published: "This quiz is live. Hosts are using the approved version, so it can't be changed here."
        case .draft, .returned: nil
        }
    }
}

enum MediaKind: String, Codable, CaseIterable, Identifiable {
    case image, audio, video

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .image: "photo"
        case .audio: "waveform"
        case .video: "video"
        }
    }

    // Size limits from the design.
    var limitMB: Int {
        switch self {
        case .image: 5
        case .audio: 10
        case .video: 25
        }
    }
}

// One attachment per question, with a text alternative so everyone can follow it.
struct QuestionMedia: Hashable {
    var kind: MediaKind
    var altText: String
    // The Cloudinary link once the file is uploaded.
    var url: String = ""
}

// A question inside a quiz being edited.
struct QuizQuestion: Identifiable, Hashable {
    let id: String
    var text = ""
    var options = ["", "", "", ""]
    var correctIndex = 0
    var explanation = ""
    var media: QuestionMedia?
    var isAIGenerated = false

    // A question needs text, four different answers and an explanation.
    var isComplete: Bool {
        !text.trimmed.isEmpty && options.allSatisfy { !$0.trimmed.isEmpty } && !hasRepeatedAnswer
            && !explanation.trimmed.isEmpty
    }

    // Two answers that are the same would make one of them wrong for no reason.
    var hasRepeatedAnswer: Bool {
        let filled = options.map(\.trimmed).filter { !$0.isEmpty }
        return Set(filled).count < filled.count
    }
}

// A quiz in the creator's library.
struct CreatorQuiz: Identifiable, Hashable {
    let id: String
    var title: String
    var category: CategoryToken
    var difficulty: Difficulty
    var timePerQuestion: Int
    var status: QuizStatus
    var questions: [QuizQuestion]
    // Admin feedback when the quiz was returned.
    var feedback: String = ""
    // Set when this draft is a new version of a published quiz.
    var revisionOf: String?
    var questionCount: Int { questions.count }

    // A new quiz with one empty question. It isn't saved until the creator saves it.
    static func blank(id: String, title: String = "", category: CategoryToken = .reasoning) -> CreatorQuiz {
        CreatorQuiz(id: id, title: title, category: category, difficulty: .medium, timePerQuestion: 20,
                    status: .draft, questions: [QuizQuestion(id: UUID().uuidString)])
    }

    // A draft copy of a published quiz. The questions get new ids, so the
    // published ones stay as they are until the admin approves the copy.
    func newVersion(id newID: String) -> CreatorQuiz {
        CreatorQuiz(id: newID, title: title, category: category, difficulty: difficulty,
                    timePerQuestion: timePerQuestion, status: .draft,
                    questions: questions.map {
                        QuizQuestion(id: UUID().uuidString, text: $0.text, options: $0.options,
                                     correctIndex: $0.correctIndex, explanation: $0.explanation,
                                     media: $0.media, isAIGenerated: $0.isAIGenerated)
                    },
                    revisionOf: id)
    }

    var categoryName: String {
        SeedData.categories.first { $0.token == category }?.name ?? category.rawValue.capitalized
    }

    var isTitleValid: Bool { (2...40).contains(title.trimmed.count) }

    // Ready to submit when it has a title and every question is complete.
    var canSubmit: Bool { isTitleValid && !questions.isEmpty && questions.allSatisfy(\.isComplete) }
}

// Counts shown on the creator dashboard.
struct CreatorStats: Hashable {
    var published: Int
    var drafts: Int
    var inReview: Int
}

// MARK: - AI

// What the creator asks the AI for.
struct AIRequest: Hashable {
    var topic = ""
    var difficulty: Difficulty = .medium
    var count = 5
    // Taken from the quiz, so the questions match its category.
    var category: CategoryToken?
    // Questions the AI shouldn't repeat, used when regenerating.
    var avoid: [String] = []

    static let counts = [3, 5, 8, 10]
    static let maxLength = 600

    // A title for a new quiz: the first sentence, without cutting a word in half.
    var suggestedTitle: String {
        let first = topic.trimmed.split(whereSeparator: { ".!?\n".contains($0) }).first.map(String.init) ?? ""
        guard first.trimmed.count > 40 else { return first.trimmed }
        let cut = first.trimmed.prefix(41)
        return String(cut[..<(cut.lastIndex(of: " ") ?? cut.index(before: cut.endIndex))])
    }

    var isValid: Bool { !topic.trimmed.isEmpty }
}

enum QuizError: LocalizedError {
    case notSignedIn

    var errorDescription: String? { "You need to be signed in to save quizzes." }
}

enum AIError: LocalizedError {
    case unavailable

    var errorDescription: String? { "Question generation unavailable" }
}

// MARK: - Leaderboard

enum LeaderboardScope: Hashable, CaseIterable {
    case weekly, allTime

    var title: String {
        switch self {
        case .weekly: "Weekly"
        case .allTime: "All time"
        }
    }
}

struct LeaderboardEntry: Identifiable, Hashable {
    let id: String
    var rank: Int
    var name: String
    var xp: Int
    var isCurrentUser = false

    // Players with the same xp share the rank, and the next one is skipped (1, 1, 3).
    static func ranked(_ players: [(id: String, name: String, xp: Int)], myID: String?) -> [LeaderboardEntry] {
        let sorted = players.sorted { ($0.xp, $1.name, $1.id) > ($1.xp, $0.name, $0.id) }
        return sorted.map { player in
            LeaderboardEntry(id: player.id, rank: (sorted.firstIndex { $0.xp == player.xp } ?? 0) + 1,
                             name: player.name, xp: player.xp, isCurrentUser: player.id == myID)
        }
    }

    // XP needed to pass the closest player above. 0 for the first place.
    static func xpToNext(for me: LeaderboardEntry, in board: [LeaderboardEntry]) -> Int {
        board.last { $0.xp > me.xp }.map { $0.xp - me.xp + 1 } ?? 0
    }
}

// The signed-in player's own position.
struct MyRanking: Hashable {
    var rank: Int
    var xp: Int
    var placesGained: Int
    var xpToNext: Int
}

extension Date {
    // e.g. "2026-W50". Weekly XP saved with an older week counts as 0,
    // so the weekly board resets without a server job.
    var weekID: String {
        let calendar = Calendar(identifier: .iso8601)
        let parts = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: self)
        return String(format: "%d-W%02d", parts.yearForWeekOfYear ?? 0, parts.weekOfYear ?? 0)
    }

    // e.g. "Dec 21 – Dec 27", the Monday to Sunday the weekly board covers.
    var weekRangeText: String {
        let calendar = Calendar(identifier: .iso8601)
        guard let week = calendar.dateInterval(of: .weekOfYear, for: self) else { return "" }
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day()
        return "\(week.start.formatted(style)) – \(week.end.addingTimeInterval(-1).formatted(style))"
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
