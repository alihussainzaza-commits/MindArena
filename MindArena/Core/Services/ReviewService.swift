//
//  ReviewService.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import Foundation

// Errors the admin can hit while reviewing.
enum ReviewError: LocalizedError {
    case feedbackRequired
    case notInReview

    var errorDescription: String? {
        switch self {
        case .feedbackRequired: "Add feedback for the creator before rejecting."
        case .notInReview: "This quiz isn't waiting for review any more. Go back and refresh the queue."
        }
    }
}

// Question review and the audit log.
protocol ReviewServiceProtocol: Sendable {
    func overview() async -> AdminOverview
    func queue() async -> [ReviewQuestion]
    func approve(_ question: ReviewQuestion, by admin: String) async throws -> ReviewQuestion
    func reject(_ question: ReviewQuestion, feedback: String, by admin: String) async throws -> ReviewQuestion
    func auditLog() async -> [AuditEntry]
    // Players send reports, admins close them.
    func report(_ report: QuestionReport) async throws
    func openReports() async -> [QuestionReport]
    func closeReport(_ report: QuestionReport, by admin: String) async throws
}

// MARK: - Test version

// Keeps changes in memory for the session so approvals show up across screens.
@MainActor
final class MockReviewService: ReviewServiceProtocol {
    static let shared = MockReviewService()

    private var questions = SeedData.reviewQueue
    private var log = SeedData.auditLog
    private var reports = [
        QuestionReport(id: "report-1", question: "Which shape has the most sides?", answer: "Octagon", quizTitle: "Mind Sprint",
                       reason: QuestionReport.Reason.unclear.rawValue, reporterName: "Alex Morgan", date: .now.addingTimeInterval(-3600))
    ]

    func overview() async -> AdminOverview {
        let pending = questions.filter { $0.status == .pending }
        var overview = AdminOverview(reports: reports.count, roleRequests: 2)
        overview.toReview = pending.count
        overview.creatorQuestions = pending.filter { $0.source == .creator }.count
        overview.aiDrafts = pending.filter { $0.source == .ai }.count
        return overview
    }

    func queue() async -> [ReviewQuestion] {
        questions
    }

    func approve(_ question: ReviewQuestion, by admin: String) async throws -> ReviewQuestion {
        var updated = question
        updated.status = .approved
        updated.feedback = ""
        save(updated)
        record(actor: admin, action: "Approved \"\(question.text)\" in \(question.quizTitle)", reason: "Quality checks passed")
        return updated
    }

    func reject(_ question: ReviewQuestion, feedback: String, by admin: String) async throws -> ReviewQuestion {
        let trimmed = feedback.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ReviewError.feedbackRequired }
        var updated = question
        updated.status = .rejected
        updated.feedback = trimmed
        save(updated)
        record(actor: admin, action: "Returned a \(question.quizTitle) question to \(question.creatorName)", reason: trimmed)
        return updated
    }

    func auditLog() async -> [AuditEntry] {
        log.sorted { $0.date > $1.date }
    }

    func report(_ report: QuestionReport) async throws { reports.append(report) }

    func openReports() async -> [QuestionReport] { reports }

    func closeReport(_ report: QuestionReport, by admin: String) async throws {
        reports.removeAll { $0.id == report.id }
        record(actor: admin, action: "Closed a report about \"\(report.question)\"", reason: report.reason)
    }

    private func save(_ question: ReviewQuestion) {
        if let index = questions.firstIndex(where: { $0.id == question.id }) {
            questions[index] = question
        }
    }

    private func record(actor: String, action: String, reason: String) {
        log.append(AuditEntry(id: UUID().uuidString, actor: actor, action: action, reason: reason, date: .now))
    }
}
