//
//  AccountAndReviewTests.swift
//  MindArenaTests
//
//  Created by Hamza Rasheed on 28/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Tests for F1 (accounts and roles) and F6 (review and notifications).

// A review queue in memory. It can refuse a decision, like the real one does
// when the creator took the quiz back.
@MainActor
private final class FakeReview: ReviewServiceProtocol {
    var questions: [ReviewQuestion]
    var refuses = false

    init(_ questions: [ReviewQuestion]) { self.questions = questions }

    func overview() async -> AdminOverview { AdminOverview() }
    func queue() async -> [ReviewQuestion] { questions }

    func approve(_ question: ReviewQuestion, by admin: String) async throws -> ReviewQuestion {
        try decide(question, .approved, "")
    }

    func reject(_ question: ReviewQuestion, feedback: String, by admin: String) async throws -> ReviewQuestion {
        try decide(question, .rejected, feedback)
    }

    private func decide(_ question: ReviewQuestion, _ status: ReviewStatus, _ feedback: String) throws -> ReviewQuestion {
        if refuses { throw ReviewError.notInReview }
        var updated = question
        updated.status = status
        updated.feedback = feedback
        questions = questions.map { $0.id == updated.id ? updated : $0 }
        return updated
    }

    func auditLog() async -> [AuditEntry] { [] }
    func report(_ report: QuestionReport) async throws {}
    func openReports() async -> [QuestionReport] { [] }
    func closeReport(_ report: QuestionReport, by admin: String) async throws {}
}

// Role requests in memory. A deleted account can only be declined.
private final class FakeRequests: RoleRequestServiceProtocol, @unchecked Sendable {
    var waiting = [RoleRequest(id: "r1", uid: "u1", displayName: "Sam", email: "", requestedRole: .challengeHost)]
    var accountIsDeleted = false

    func pendingRequests() async throws -> [RoleRequest] { waiting }
    func admins() async throws -> [AdminMember] { [] }
    func approve(_ request: RoleRequest, by admin: AppUser) async throws {
        if accountIsDeleted { throw RoleRequestError.accountDeleted }
        waiting.removeAll { $0.id == request.id }
    }
    func decline(_ request: RoleRequest, by admin: AppUser) async throws {
        waiting.removeAll { $0.id == request.id }
    }
}

@MainActor
struct AccountTests {
    private func firebaseError(_ code: Int) -> NSError { NSError(domain: "FIRAuthErrorDomain", code: code) }

    // The Arabic keyboard adds a hidden mark in front of the email.
    @Test(arguments: ["\u{200F}sam@test.com", " Sam@Test.com ", "sam@test.com\u{200E}"])
    func emailIsCleaned(typed: String) {
        #expect(FirebaseAuthService.cleanEmail(typed) == "sam@test.com")
    }

    @Test func eachLoginProblemHasItsOwnMessage() {
        #expect(FirebaseAuthService.map(firebaseError(17008)) == .invalidEmail)
        #expect(FirebaseAuthService.map(firebaseError(17009)) == .invalidCredentials)
        #expect(FirebaseAuthService.map(firebaseError(17007)) == .duplicateEmail)
        // Being offline isn't a wrong password.
        #expect(FirebaseAuthService.map(firebaseError(17020)) != .invalidCredentials)
    }

    // The same message, so nobody can find out which emails have an account.
    @Test func unknownEmailLooksLikeAWrongPassword() {
        #expect(FirebaseAuthService.map(firebaseError(17011)) == FirebaseAuthService.map(firebaseError(17009)))
    }

    @Test func creatorsAndHostsNeedApproval() {
        #expect(UserRole.openToApply == [.quizCreator, .challengeHost])
        #expect(UserRole.openToApply.allSatisfy { !$0.responsibilities.isEmpty })
        #expect(UserRole.quizCreator.requiresApproval && UserRole.challengeHost.requiresApproval)
        #expect(!UserRole.player.requiresApproval)
    }

    @Test func everyoneSignsUpAsAPlayerAndCanApplyOnce() async {
        let session = SessionStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        await session.signUp(displayName: "Sam", email: "sam@test.com", password: "12345678", birthDate: .distantPast)
        #expect(session.role == .player)
        #expect(session.currentUser?.pendingRoleRequest == nil)
        #expect(session.justRequestedRole == nil)

        await session.requestRole(.admin)
        #expect(session.currentUser?.pendingRoleRequest == nil)

        await session.requestRole(.quizCreator)
        await session.requestRole(.challengeHost)
        #expect(session.role == .player)
        #expect(session.currentUser?.pendingRoleRequest == .quizCreator)
        #expect(session.justRequestedRole == .quizCreator)
    }

    // MARK: Role requests

    @Test func onlyAdminsCanDecide() async {
        let service = FakeRequests()
        let model = RoleRequestsViewModel(service: service)
        await model.load()
        await model.decide(model.requests[0], approve: true, admin: SeedData.player)
        #expect(service.waiting.count == 1)
        #expect(model.errorMessage != nil)

        await model.decide(model.requests[0], approve: true, admin: SeedData.admin)
        #expect(service.waiting.isEmpty)
        #expect(model.requests.isEmpty)
    }

    @Test func requestOfADeletedAccountCanBeCleared() async {
        let service = FakeRequests()
        service.accountIsDeleted = true
        let model = RoleRequestsViewModel(service: service)
        await model.load()
        await model.decide(model.requests[0], approve: true, admin: SeedData.admin)
        #expect(model.requests.count == 1)
        #expect(model.errorMessage?.contains("deleted") == true)

        await model.decide(model.requests[0], approve: false, admin: SeedData.admin)
        #expect(model.requests.isEmpty)
        #expect(model.errorMessage == nil)
    }
}

@MainActor
struct ReviewTests {
    private func question(_ id: String, quiz: String = "q1", title: String = "Logic", status: ReviewStatus = .pending) -> ReviewQuestion {
        ReviewQuestion(id: id, quizTitle: title, creatorName: "Nina", category: .reasoning, difficulty: .easy,
                       source: .creator, text: "Question \(id)", options: ["1", "2", "3", "4"], correctIndex: 0,
                       explanation: "Because", status: status, quizId: quiz)
    }

    @Test func approvingNeedsAllThreeChecks() async {
        let model = QuestionReviewViewModel(question: question("a"), service: FakeReview([question("a")]))
        #expect(!model.canApprove)
        model.toggle(.verified)
        model.toggle(.wording)
        #expect(!model.canApprove)
        model.toggle(.clean)
        #expect(model.canApprove)
        #expect(await model.approve(by: "Taylor")?.status == .approved)
        // It can't be approved twice.
        #expect(!model.canApprove)
    }

    @Test func rejectingNeedsRealFeedback() async {
        let model = QuestionReviewViewModel(question: question("a"), service: FakeReview([question("a")]))
        model.feedback = "  \n "
        #expect(!model.hasFeedback)
        model.feedback = "Explain the rule"
        #expect(model.hasFeedback)
        #expect(await model.reject(by: "Taylor")?.feedback == "Explain the rule")
        await #expect(throws: ReviewError.self) {
            try await MockReviewService().reject(question("a"), feedback: " ", by: "Taylor")
        }
    }

    @Test func quizTakenBackShowsAMessage() async {
        let service = FakeReview([question("a")])
        service.refuses = true
        let model = QuestionReviewViewModel(question: question("a"), service: service)
        model.feedback = "Too hard"
        #expect(await model.reject(by: "Taylor") == nil)
        #expect(model.errorMessage != nil)
        #expect(model.isPending)
    }

    @Test func newVersionHasItsOwnGroup() async {
        let model = ReviewQueueViewModel(service: FakeReview([
            question("a", quiz: "old", status: .approved), question("b", quiz: "new", status: .approved),
            question("c", quiz: "new")
        ]))
        await model.load()
        model.tab = .approved
        #expect(model.groups.map(\.id) == ["old", "new"])
        #expect(model.groups.allSatisfy { $0.questions.count == 1 })
        #expect(model.count(.pending) == 1)
    }

    @Test func nextPendingQuestionOpensAfterADecision() async throws {
        let service = FakeReview([question("a"), question("b")])
        let model = ReviewQueueViewModel(service: service)
        await model.load()
        model.selectFirstPending()
        #expect(model.selected?.id == "a")
        await model.decided(try await service.approve(question("a"), by: "Taylor"))
        #expect(model.selected?.id == "b")
        await model.decided(try await service.approve(question("b"), by: "Taylor"))
        #expect(model.selected == nil)
    }

    // MARK: Notifications

    @Test(arguments: [UserRole.player, .quizCreator, .challengeHost, .admin])
    func readingNotifications(role: UserRole) async throws {
        let model = NotificationCentreViewModel(role: role, service: MockNotificationService())
        await model.load()
        #expect(model.items.allSatisfy { $0.role == role })
        #expect(model.items.map(\.date) == model.items.map(\.date).sorted(by: >))

        let before = model.unreadCount
        if let unread = model.items.first(where: { !$0.isRead }) {
            await model.open(unread)
            #expect(model.unreadCount == before - 1)
        }
        await model.markAllRead()
        #expect(model.unreadCount == 0)
    }
}
