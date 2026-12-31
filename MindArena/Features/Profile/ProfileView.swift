//
//  ProfileView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Screens the profile can push to.
enum ProfileRoute: Hashable {
    case accountDetails
    case accessibility
}

// The profile screen. Shows the user's card and settings, plus a few extra
// sections depending on their role.
struct ProfileView: View {
    let role: UserRole
    @Environment(SessionStore.self) private var session
    // The creator's quizzes, nil until they load.
    @State private var myQuizzes: [CreatorQuiz]?
    @State private var cleanMessage = "Old rooms, test quizzes and empty drafts"
    @State private var seedMessage = "Deletes test data and writes the demo data"

    private var user: AppUser {
        session.currentUser ?? SeedData.allPersonas.first { $0.role == role } ?? SeedData.player
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                userCard

                // Creators and hosts can play too.
                if role != .admin {
                    progressSection
                }

                roleSpecificSection

                settingsSection

                SecondaryButton("Sign out", icon: "rectangle.portrait.and.arrow.forward") {
                    session.signOut()
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Profile")
        .navigationDestination(for: ProfileRoute.self) { destination(for: $0) }
        .task {
            await session.refreshWeeklyRank()
            if role == .quizCreator { myQuizzes = await FirestoreQuizService().quizzes() }
        }
    }

    private func count(_ status: QuizStatus) -> String {
        guard let myQuizzes else { return "–" }
        return "\(myQuizzes.filter { $0.status == status }.count)"
    }

    // MARK: Sections

    private var userCard: some View {
        HStack(spacing: MASpacing.md) {
            AvatarInitials(name: user.displayName, size: 60, tint: user.avatarTint,
                           hasGoldRing: role != .admin && user.has(.mastermind))
            VStack(alignment: .leading, spacing: 2) {
                Text(user.role.displayName.uppercased())
                    .font(MAFont.contextLabel)
                    .foregroundStyle(Color.ma.textMuted)
                Text(user.displayName)
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                if !user.email.isEmpty {
                    Text(user.email)
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
                if let pending = user.pendingRoleRequest {
                    Label("\(pending.displayName) request pending", systemImage: "clock")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textWarning)
                }
            }
            Spacer()
            if role != .admin {
                LevelBadge(reward: LevelSystem.reward(forLevel: user.level), size: 52)
            }
        }
        .headerBlock()
    }

    // Level, XP and rank, only shown for players.
    private var progressSection: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text("Progress")
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
            HStack(spacing: MASpacing.md) {
                MetricTile(value: "\(user.level)", label: LevelSystem.title(forLevel: user.level), icon: "star")
                MetricTile(value: user.totalXP.formatted(), label: "Total XP", icon: "bolt")
                MetricTile(value: user.weeklyRank > 0 ? "#\(user.weeklyRank)" : "–", label: "Weekly rank", icon: "chart.bar")
            }
            NavigationLink {
                LevelsInfoView()
            } label: {
                ListRow(title: "Levels", detail: nil,
                        icon: "lock.open", tint: Color.ma.language, trailing: "View")
            }
            .buttonStyle(.pressable)
            NavigationLink {
                BadgesView()
            } label: {
                ListRow(title: "Badges",
                        detail: nil,
                        icon: "medal", tint: Color.ma.general, trailing: "View")
            }
            .buttonStyle(.pressable)
            NavigationLink {
                LeaderboardView()
            } label: {
                ListRow(title: "Leaderboard",
                        detail: nil,
                        icon: "crown", tint: Color.ma.reasoning, trailing: "View")
            }
            .buttonStyle(.pressable)
        }
    }

    // Extra sections that only make sense for certain roles.
    @ViewBuilder
    private var roleSpecificSection: some View {
        switch role {
        case .quizCreator:
            section("Quiz stats") {
                HStack(spacing: MASpacing.md) {
                    MetricTile(value: count(.published), label: "Published", icon: "checkmark.seal")
                    MetricTile(value: count(.draft), label: "Drafts", icon: "pencil")
                    MetricTile(value: count(.inReview), label: "In review", icon: "hourglass")
                }
            }
        case .admin:
            section("Admin") {
                VStack(spacing: MASpacing.sm) {
                    NavigationLink { RoleRequestsView() } label: {
                        ListRow(title: "Users & roles", icon: "person.2", tint: Color.ma.reasoning, trailing: "Manage")
                    }
                    NavigationLink { DemoStudioView() } label: {
                        ListRow(title: "Demo mode", detail: "Fill rooms and tournaments", icon: "person.3",
                                tint: Color.ma.language, trailing: "Open")
                    }
                    #if DEBUG
                    // Only in debug builds, for the demo data.
                    Button {
                        Task { await cleanUp() }
                    } label: {
                        ListRow(title: "Delete test data", detail: cleanMessage,
                                icon: "trash", tint: Color.ma.creativity, trailing: "Run")
                    }
                    Button {
                        Task { await seedDemoData() }
                    } label: {
                        ListRow(title: "Seed demo data", detail: seedMessage,
                                icon: "tray.and.arrow.down", tint: Color.ma.memory, trailing: "Run")
                    }
                    #endif
                }
                .buttonStyle(.pressable)
            }
        case .player:
            // Hidden once a role is approved, until the player opens the new dashboard.
            if session.grantedRole == nil {
                section("Apply for a role") { RoleApplicationCards() }
            }
        case .challengeHost, .guest:
            EmptyView()
        }
    }

    private var settingsSection: some View {
        section("Settings") {
            VStack(spacing: MASpacing.sm) {
                NavigationLink(value: ProfileRoute.accountDetails) {
                    ListRow(title: "Account details", detail: nil,
                            icon: "person.text.rectangle", tint: Color.ma.reasoning, trailing: "Edit")
                }
                NavigationLink(value: ProfileRoute.accessibility) {
                    ListRow(title: "Preferences",
                            detail: nil,
                            icon: "paintpalette", tint: Color.ma.creativity, trailing: "Open")
                }
                NavigationLink {
                    NotificationCentreView(role: role)
                } label: {
                    ListRow(title: "Notifications", detail: nil,
                            icon: "bell", tint: Color.ma.general, trailing: "Open")
                }
                NavigationLink {
                    TermsView()
                } label: {
                    ListRow(title: "Terms and Privacy", detail: nil,
                            icon: "doc.text", tint: Color.ma.language, trailing: "Read")
                }
            }
            .buttonStyle(.pressable)
        }
    }

    private func cleanUp() async {
        cleanMessage = "Deleting…"
        do {
            let deleted = try await DemoSeeder.cleanUp()
            print("Deleted test data:\n\(deleted.joined(separator: "\n"))")
            cleanMessage = deleted.isEmpty ? "Nothing to delete" : "Deleted \(deleted.count) items"
        } catch {
            cleanMessage = "Couldn't finish: \(error.localizedDescription)"
        }
    }

    private func seedDemoData() async {
        seedMessage = "Seeding…"
        // Step name goes in the error so we know which part failed.
        var step = "categories"
        do {
            try await DemoSeeder.seedCategories()
            step = "clean-up"
            _ = try await DemoSeeder.cleanUp()
            step = "tournaments"
            try await DemoSeeder.seedTournaments()
            step = "review"
            try await DemoSeeder.seedReviewAndNotifications()
            step = "quizzes"
            try await DemoSeeder.seedQuizzesAndLeaderboard()
            step = "progress"
            try await DemoSeeder.seedProgress()
            seedMessage = "Demo data saved to Firestore"
        } catch {
            seedMessage = "Couldn't seed (\(step)): \(error.localizedDescription)"
        }
    }

    // Small helper for a titled section.
    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text(title)
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
            content()
        }
    }

    @ViewBuilder
    private func destination(for route: ProfileRoute) -> some View {
        switch route {
        case .accountDetails:
            AccountDetailsView()
        case .accessibility:
            AccessibilitySettingsView()
        }
    }
}

#Preview("Player") {
    NavigationStack {
        ProfileView(role: .player)
            .environment({
                let store = SessionStore()
                store.debugSignIn(as: SeedData.player)
                return store
            }())
    }
}

#Preview("Admin") {
    NavigationStack {
        ProfileView(role: .admin)
            .environment({
                let store = SessionStore()
                store.debugSignIn(as: SeedData.admin)
                return store
            }())
    }
}
