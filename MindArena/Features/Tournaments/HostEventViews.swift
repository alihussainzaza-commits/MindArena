//
//  HostEventViews.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// MARK: - Events tab

// The host's tournaments, split into Upcoming / Completed.
struct HostEventsView: View {
    @Environment(HostRouter.self) private var router
    @State private var tournaments: [Tournament] = []
    @State private var showCompleted = false
    @State private var isLoading = true

    private let service: TournamentServiceProtocol = FirestoreTournamentService()

    private var visible: [Tournament] {
        tournaments.filter { showCompleted ? $0.status == .completed : $0.status != .completed && $0.status != .cancelled }
    }

    var body: some View {
        RoomScreen(navigationTitle: "Events", isWide: true) {
            ScreenHeader(contextLabel: "Challenge Host · Events", title: "Your tournaments")

            SegmentedTabs(options: [false, true], titleFor: { $0 ? "Completed" : "Upcoming" },
                          selection: $showCompleted)

            PrimaryButton("Create tournament", icon: "plus") { router.push(.createRoom) }

            if isLoading {
                ProgressView("Loading events…")
                    .frame(maxWidth: .infinity)
            } else if visible.isEmpty {
                EmptyStateView(icon: "calendar", title: "No events here",
                               message: "Tournaments you publish will appear here.")
            } else {
                CardGrid {
                    ForEach(visible) { tournament in
                        Button {
                            router.push(.event(tournament))
                        } label: {
                            ListRow(title: tournament.name,
                                    detail: "\(tournament.scheduleText) · \(tournament.registrationText)",
                                    icon: "trophy", tint: tournament.category.color, trailing: "Manage")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func load() async {
        tournaments = await service.hostedTournaments()
        isLoading = false
    }
}

// MARK: - Event management

struct HostEventManagementView: View {
    // Loaded again each time, so it's right after running rounds.
    @State private var tournament: Tournament
    @Environment(HostRouter.self) private var router
    @State private var showCancel = false

    private let service: TournamentServiceProtocol = FirestoreTournamentService()

    init(tournament: Tournament) {
        _tournament = State(initialValue: tournament)
    }

    var body: some View {
        RoomScreen(navigationTitle: tournament.name, isWide: true) {
            ScreenHeader(contextLabel: "Challenge Host · Event", title: "Manage \(tournament.name)")

            CardView {
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Label(tournament.status.title, systemImage: "circle.fill")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textLink)
                    Label("\(tournament.quizTitle) · \(tournament.categoryName)", systemImage: "list.bullet.rectangle")
                    Label(tournament.scheduleText, systemImage: "calendar")
                    Label("\(tournament.registrationText) · \(tournament.rounds) rounds", systemImage: "person.3")
                }
                .font(MAFont.caption)
                .foregroundStyle(Color.ma.textPrimary)
            }

            CardGrid {
                if tournament.status != .cancelled {
                    actionRow(tournament.status == .live ? "Watch live" : "Tournament and bracket",
                              icon: "play.circle", route: .rounds(tournament))
                }
                if tournament.canEdit {
                    actionRow("Edit schedule and rules", icon: "slider.horizontal.3", route: .editEvent(tournament))
                }
                actionRow("Review submitted quizzes", icon: "tray.full", route: .submissions(tournament))
                actionRow("Players", icon: "person.3", route: .registrations(tournament))
            }

            InfoNote(text: "The tournament and its rounds start by themselves, also when you aren't here. Players who don't show up lose their match.",
                     icon: "info.circle")

            if tournament.status != .completed && tournament.status != .cancelled {
                SecondaryButton("Cancel tournament", icon: "xmark.circle") { showCancel = true }
            }
        }
        .task(id: router.path.count) { tournament = await service.refresh(tournament) }
        .sheet(isPresented: $showCancel) {
            CancelEventSheet(tournament: tournament) { reason in
                Task {
                    await service.cancel(tournament, reason: reason)
                    router.replaceTop(with: .eventCancelled(tournament, reason))
                }
            }
        }
    }

    private func actionRow(_ title: String, icon: String, route: HostRoute) -> some View {
        Button {
            router.push(route)
        } label: {
            ListRow(title: title, icon: icon, tint: Color.ma.general, trailing: "Open")
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Registrations

struct HostRegistrationsView: View {
    let tournament: Tournament
    @Environment(HostRouter.self) private var router
    @State private var registrations: [TournamentRegistration] = []
    @State private var isLoading = true
    // Rows get taller with the text size.
    @ScaledMetric private var rowHeight: CGFloat = 60

    private let service: TournamentServiceProtocol = FirestoreTournamentService()

    @State private var removing: TournamentRegistration?
    @State private var hasFailed = false

    private var isOver: Bool { tournament.status == .completed || tournament.status == .cancelled }

    var body: some View {
        RoomScreen(navigationTitle: "Registrations") {
            ScreenHeader(contextLabel: "Challenge Host · \(tournament.name)",
                         title: "Players",
                         subtitle: tournament.registrationText)

            if isLoading {
                ProgressView("Loading players…")
                    .frame(maxWidth: .infinity)
            } else if registrations.isEmpty {
                EmptyStateView(icon: "person.3", title: "Nobody has registered yet",
                               message: "Players appear here when they register.")
            } else {
                List {
                    ForEach(registrations) { registration in
                        HStack(spacing: MASpacing.md) {
                            AvatarInitials(name: registration.name, size: 36, tint: Color.ma.reasoning)
                            Text(registration.name)
                                .font(MAFont.rowTitle)
                            Spacer()
                            if registration.removedAt != nil {
                                Text("Removed")
                                    .font(MAFont.caption)
                                    .foregroundStyle(Color.ma.textMuted)
                            } else if !isOver {
                                Button("Remove") { removing = registration }
                                    .font(MAFont.caption.weight(.semibold))
                                    .foregroundStyle(Color.ma.textError)
                                    .frame(minHeight: MASize.hitTarget)
                                    .accessibilityLabel("Remove \(registration.name)")
                            }
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.ma.bgSurface)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .frame(height: CGFloat(max(registrations.count, 1)) * rowHeight + 40)
                .foregroundStyle(Color.ma.textPrimary)
            }

            InfoNote(text: "You can remove a player at any time. During a match their opponent goes through.",
                     icon: "info.circle")

            PrimaryButton("View tournament bracket", icon: "square.grid.3x3") {
                router.push(.bracket(tournament))
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .confirmationDialog("Remove \(removing?.name ?? "this player")?", isPresented: Binding(
            get: { removing != nil },
            set: { if !$0 { removing = nil } }
        ), titleVisibility: .visible, presenting: removing) { player in
            Button("Remove", role: .destructive) {
                Task {
                    do { try await service.remove(player.id, from: tournament) } catch { hasFailed = true }
                    await load()
                }
            }
        } message: { _ in
            Text("They can't come back to this tournament.")
        }
        .alert("The player couldn't be removed", isPresented: $hasFailed) {
            Button("OK") {}
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func load() async {
        registrations = await service.registrations(for: tournament)
        isLoading = false
    }
}

// MARK: - Quiz submissions

struct HostQuizSubmissionsView: View {
    let tournament: Tournament
    @State private var submissions: [QuizSubmission] = []
    @State private var declining: QuizSubmission?

    private let service: TournamentServiceProtocol = FirestoreTournamentService()

    var body: some View {
        RoomScreen(navigationTitle: "Submissions") {
            ScreenHeader(contextLabel: "Challenge Host · \(tournament.name)",
                         title: "Choose quality content",
                         subtitle: "Creators offered these published quizzes for your event.")

            VStack(spacing: MASpacing.md) {
                ForEach(submissions) { submission in
                    submissionCard(submission)
                }
            }

            InfoNote(text: "Only published questions are eligible. Hosts choose event content; admins alone approve question accuracy.",
                     icon: "checkmark.shield")
        }
        .task {
            if submissions.isEmpty { submissions = await service.submissions(for: tournament) }
        }
        .sheet(item: $declining) { submission in
            DeclineSubmissionSheet(submission: submission) { feedback in
                update(submission.id) {
                    $0.status = .declined
                    $0.feedback = feedback
                }
            }
        }
    }

    private func submissionCard(_ submission: QuizSubmission) -> some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Text(submission.quizTitle)
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(submission.creatorName) · Published · \(submission.questionCount) approved questions")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text("Submitted for \(tournament.name)")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)

                switch submission.status {
                case .pending:
                    AdaptiveStack(spacing: MASpacing.sm) {
                        PrimaryButton("Accept quiz", icon: "checkmark") {
                            update(submission.id) { $0.status = .accepted }
                        }
                        SecondaryButton("Decline") { declining = submission }
                    }
                case .accepted:
                    Label("Accepted for this event", systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.semibold))
                        .foregroundStyle(Color.ma.textCorrect)
                case .declined:
                    VStack(alignment: .leading, spacing: MASpacing.xs) {
                        Label("Submission declined", systemImage: "xmark.circle.fill")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(Color.ma.textError)
                        Text("Feedback: \(submission.feedback) \(submission.creatorName) is notified; its published status is unchanged.")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                    }
                }
            }
        }
    }

    private func update(_ id: String, _ change: (inout QuizSubmission) -> Void) {
        guard let index = submissions.firstIndex(where: { $0.id == id }) else { return }
        change(&submissions[index])
    }
}

// Declining needs feedback for the creator.
private struct DeclineSubmissionSheet: View {
    let submission: QuizSubmission
    let onConfirm: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var feedback = ""

    private var isValid: Bool { !feedback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Decline") {
                ScreenHeader(contextLabel: "Challenge Host · Submissions",
                             title: "Decline \(submission.quizTitle)?",
                             subtitle: "Tell \(submission.creatorName) why. Feedback is required.")
                MATextField(title: "Feedback", text: $feedback,
                            placeholder: "e.g. This quiz does not match the event topic.")
                DestructiveButton(title: "Decline with feedback", icon: "xmark") {
                    onConfirm(feedback.trimmingCharacters(in: .whitespacesAndNewlines))
                    dismiss()
                }
                .disabled(!isValid)
                .opacity(isValid ? 1 : 0.5)
                SecondaryButton("Back to submissions") { dismiss() }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Cancel event

struct CancelEventSheet: View {
    let tournament: Tournament
    let onConfirm: (CancelReason) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var reason: CancelReason = .scheduling

    var body: some View {
        NavigationStack {
            RoomScreen(navigationTitle: "Cancel event") {
                ScreenHeader(contextLabel: "Challenge Host · \(tournament.name)",
                             title: "Cancel \(tournament.name)?",
                             subtitle: "\(tournament.registeredCount) players will be notified")
                InfoNote(text: "Registration closes and all scheduled rounds are cancelled. Completed results, if any, stay in history.",
                         icon: "exclamationmark.triangle", tint: Color.ma.textWarning)
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    RoomSectionHeader(title: "Reason")
                    Picker("Reason", selection: $reason) {
                        ForEach(CancelReason.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .tint(Color.ma.textLink)
                }
                VStack(spacing: MASpacing.sm) {
                    DestructiveButton(title: "Confirm cancellation", icon: "xmark.circle") {
                        dismiss()
                        onConfirm(reason)
                    }
                    SecondaryButton("Keep tournament") { dismiss() }
                }
            }
        }
    }
}

struct EventCancelledView: View {
    let tournament: Tournament
    let reason: CancelReason
    @Environment(HostRouter.self) private var router

    var body: some View {
        RoomScreen(navigationTitle: "Cancelled") {
            ScreenHeader(contextLabel: "Challenge Host · \(tournament.name)", title: "Tournament cancelled")
            CardView {
                VStack(alignment: .leading, spacing: MASpacing.sm) {
                    Label("Outcome: \(reason.rawValue)", systemImage: "xmark.circle.fill")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("Registration is closed and all registered players are notified.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
            PrimaryButton("Back to events", icon: "chevron.left") { router.popToRoot() }
        }
        .navigationBarBackButtonHidden()
    }
}

#Preview("Event management · dark") {
    NavigationStack {
        HostEventManagementView(tournament: SeedData.tournaments[0]).hostDestinations()
    }
    .environment(HostRouter())
    .environment(SessionStore())
    .preferredColorScheme(.dark)
}

#Preview("Submissions · light") {
    NavigationStack {
        HostQuizSubmissionsView(tournament: SeedData.tournaments[0])
    }
    .preferredColorScheme(.light)
}

#Preview("Registrations · dark") {
    NavigationStack {
        HostRegistrationsView(tournament: SeedData.tournaments[0])
    }
    .environment(HostRouter())
    .preferredColorScheme(.dark)
}
