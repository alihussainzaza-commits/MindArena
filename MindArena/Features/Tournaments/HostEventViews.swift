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

            PrimaryButton("Create tournament", icon: "plus") { router.push(.createTournament) }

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
                        .buttonStyle(.pressable)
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
    @State private var isWorking = false
    @State private var errorMessage: String?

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
                    actionRow(tournament.isRegistered ? "Open and play" : tournament.status == .live ? "Watch live" : "Tournament and bracket",
                              icon: "play.circle", route: .rounds(tournament))
                }
                if tournament.canEdit {
                    actionRow("Edit schedule and rules", icon: "slider.horizontal.3", route: .editEvent(tournament))
                }
                actionRow("Players", icon: "person.3", route: .registrations(tournament))
            }

            InfoNote(text: "The tournament and its rounds start by themselves, also when you aren't here. Players who don't show up lose their match.",
                     icon: "info.circle")

            if tournament.canEdit {
                SecondaryButton(isWorking ? "Saving…" : tournament.isRegistered ? "Stop playing, only monitor" : "Play in this tournament",
                                icon: tournament.isRegistered ? "eye" : "gamecontroller") {
                    Task { await changeRole() }
                }
                .disabled(isWorking)
            }

            if tournament.status != .completed && tournament.status != .cancelled {
                SecondaryButton("Cancel tournament", icon: "xmark.circle") { showCancel = true }
            }
        }
        .task(id: router.path.count) { tournament = await service.refresh(tournament) }
        .alert("Tournament", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(errorMessage ?? "")
        }
        .sheet(isPresented: $showCancel) {
            CancelEventSheet(tournament: tournament) { reason in
                Task {
                    await service.cancel(tournament, reason: reason)
                    router.replaceTop(with: .eventCancelled(tournament, reason))
                }
            }
        }
    }

    // Takes a place in the tournament, or gives it back.
    private func changeRole() async {
        isWorking = true
        defer { isWorking = false }
        do {
            tournament = tournament.isRegistered ? try await service.withdraw(from: tournament)
                                                 : try await service.register(for: tournament)
        } catch RoomJoinError.full {
            errorMessage = "This tournament is full."
        } catch {
            errorMessage = (error as? TournamentError)?.errorDescription ?? "That didn't work. Check your connection and try again."
        }
    }

    private func actionRow(_ title: String, icon: String, route: HostRoute) -> some View {
        Button {
            router.push(route)
        } label: {
            ListRow(title: title, icon: icon, tint: Color.ma.general, trailing: "Open")
        }
        .buttonStyle(.pressable)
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

    // A host who plays can't remove their opponents once it has started.
    private var canRemove: Bool {
        tournament.canEdit || (tournament.status == .live && !tournament.isRegistered)
    }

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
                            } else if canRemove {
                                Button("Remove") { removing = registration }
                                    .font(MAFont.caption.weight(.semibold))
                                    .foregroundStyle(Color.ma.textError)
                                    .frame(minHeight: MASize.hitTarget)
                                    .accessibilityLabel("Remove \(registration.name)")
                            }
                        }
                        .buttonStyle(.pressable)
                        .listRowBackground(Color.ma.bgSurface)
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
                .scrollDisabled(true)
                .frame(height: CGFloat(max(registrations.count, 1)) * rowHeight + 40)
                .foregroundStyle(Color.ma.textPrimary)
            }

            InfoNote(text: tournament.isRegistered ? "You play too, so you can only remove players before the start."
                                                  : "You can remove a player at any time. During a match their opponent goes through.",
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

#Preview("Registrations · dark") {
    NavigationStack {
        HostRegistrationsView(tournament: SeedData.tournaments[0])
    }
    .environment(HostRouter())
    .preferredColorScheme(.dark)
}
