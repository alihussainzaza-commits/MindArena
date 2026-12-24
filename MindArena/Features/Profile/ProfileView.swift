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
    case placeholder(title: String)
}

// The profile screen. Shows the user's card and settings, plus a few extra
// sections depending on their role.
struct ProfileView: View {
    let role: UserRole
    @Environment(SessionStore.self) private var session
    // The creator's quizzes, nil until they load.
    @State private var myQuizzes: [CreatorQuiz]?
    @State private var seedMessage = "Writes the categories to Firestore"

    private var user: AppUser {
        session.currentUser ?? SeedData.allPersonas.first { $0.role == role } ?? SeedData.player
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                userCard

                if role == .player {
                    progressSection
                }

                roleSpecificSection

                settingsSection

                SecondaryButton("Sign out", icon: "rectangle.portrait.and.arrow.forward") {
                    session.signOut()
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ProfileRoute.self) { destination(for: $0) }
        .task {
            if role == .quizCreator { myQuizzes = await FirestoreQuizService().quizzes() }
        }
    }

    private func count(_ status: QuizStatus) -> String {
        guard let myQuizzes else { return "–" }
        return "\(myQuizzes.filter { $0.status == status }.count)"
    }

    // MARK: Sections

    private var userCard: some View {
        CardView {
            HStack(spacing: MASpacing.md) {
                AvatarInitials(name: user.displayName, size: 60)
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
            }
        }
    }

    // Level, XP and rank, only shown for players.
    private var progressSection: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text("Your progress")
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)
            HStack(spacing: MASpacing.md) {
                MetricTile(value: "\(user.level)", label: LevelSystem.title(forLevel: user.level), icon: "star")
                MetricTile(value: user.totalXP.formatted(), label: "Total XP", icon: "bolt")
                MetricTile(value: user.weeklyRank > 0 ? "#\(user.weeklyRank)" : "–", label: "Weekly rank", icon: "chart.bar")
            }
            NavigationLink {
                BadgesView()
            } label: {
                ListRow(title: "Achievements & history",
                        detail: "Badges earned and recent matches",
                        icon: "medal", tint: Color.ma.general, trailing: "View")
            }
            .buttonStyle(.plain)
            NavigationLink {
                LeaderboardView()
            } label: {
                ListRow(title: "Leaderboard",
                        detail: "See where you rank this week",
                        icon: "crown", tint: Color.ma.reasoning, trailing: "View")
            }
            .buttonStyle(.plain)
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
        case .challengeHost:
            section("Hosting") {
                NavigationLink(value: ProfileRoute.placeholder(title: "Hosting defaults")) {
                    ListRow(title: "Hosting defaults",
                            detail: "Default timer, player limit and visibility",
                            icon: "slider.horizontal.3", tint: Color.ma.creativity, trailing: "Edit")
                }
                .buttonStyle(.plain)
            }
        case .admin:
            section("Administration") {
                VStack(spacing: MASpacing.sm) {
                    NavigationLink { RoleRequestsView() } label: {
                        ListRow(title: "Users & roles", icon: "person.2", tint: Color.ma.reasoning, trailing: "Manage")
                    }
                    NavigationLink(value: ProfileRoute.placeholder(title: "Security & 2FA")) {
                        ListRow(title: "Security & 2FA", icon: "lock", tint: Color.ma.general, trailing: "Open")
                    }
                    NavigationLink(value: ProfileRoute.placeholder(title: "Active sessions")) {
                        ListRow(title: "Active sessions", icon: "checkmark.shield", tint: Color.ma.language, trailing: "View")
                    }
                    #if DEBUG
                    // Only in debug builds, fills Firestore with the starting categories.
                    Button {
                        Task { await seedDemoData() }
                    } label: {
                        ListRow(title: "Seed demo data", detail: seedMessage,
                                icon: "tray.and.arrow.down", tint: Color.ma.memory, trailing: "Run")
                    }
                    #endif
                }
                .buttonStyle(.plain)
            }
        case .player, .guest:
            EmptyView()
        }
    }

    private var settingsSection: some View {
        section("Settings") {
            VStack(spacing: MASpacing.sm) {
                NavigationLink(value: ProfileRoute.accountDetails) {
                    ListRow(title: "Account details", detail: "Name and email",
                            icon: "person.text.rectangle", tint: Color.ma.reasoning, trailing: "Edit")
                }
                NavigationLink(value: ProfileRoute.accessibility) {
                    ListRow(title: "Accessibility & preferences",
                            detail: "Motion, sound, text size, age range",
                            icon: "accessibility", tint: Color.ma.creativity, trailing: "Open")
                }
                NavigationLink {
                    NotificationCentreView(role: role)
                } label: {
                    ListRow(title: "Notifications", detail: "Your alerts and reminders",
                            icon: "bell", tint: Color.ma.general, trailing: "Open")
                }
                NavigationLink {
                    TermsView()
                } label: {
                    ListRow(title: "Terms and Privacy", detail: "The rules and your data",
                            icon: "doc.text", tint: Color.ma.language, trailing: "Read")
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func seedDemoData() async {
        seedMessage = "Seeding…"
        // Step name goes in the error so we know which part failed.
        var step = "categories"
        do {
            try await DemoSeeder.seedCategories()
            step = "rooms"
            try await DemoSeeder.seedRoomsAndTournaments()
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
        case .placeholder(let title):
            SectionPlaceholder(role: role, title: title)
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
