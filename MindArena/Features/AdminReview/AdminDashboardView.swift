//
//  AdminDashboardView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

@MainActor
@Observable
final class AdminDashboardViewModel {
    private(set) var overview: AdminOverview?
    private(set) var recent: [AuditEntry] = []

    private let service: ReviewServiceProtocol

    init(service: ReviewServiceProtocol? = nil) {
        self.service = service ?? MockReviewService.shared
    }

    func load() async {
        overview = await service.overview()
        recent = Array(await service.auditLog().prefix(3))
    }
}

struct AdminDashboardView: View {
    @Environment(SessionStore.self) private var session
    @Environment(AdminRouter.self) private var router
    @State private var model = AdminDashboardViewModel()
    @State private var comingSoon: String?

    private var adminName: String { session.currentUser?.displayName ?? SeedData.admin.displayName }

    var body: some View {
        RoomScreen(navigationTitle: "Review") {
            ScreenHeader(contextLabel: "Admin · \(adminName)",
                         title: "Platform overview",
                         subtitle: "Protect content quality, review submissions, and keep the community safe.")

            if let overview = model.overview {
                HStack(spacing: MASpacing.md) {
                    MetricTile(value: "\(overview.toReview)", label: "To review", icon: "tray.full")
                    MetricTile(value: "\(overview.reports)", label: "Reports", icon: "flag")
                    MetricTile(value: "\(overview.onlineNow)", label: "Online now", icon: "person.2")
                }

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        Text("Question review queue")
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text("\(overview.creatorQuestions) creator questions + \(overview.aiDrafts) AI-assisted drafts are waiting for approval.")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                        PrimaryButton("Review submissions", icon: "checkmark.shield") {
                            router.push(.queue)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Needs your attention")
                    VStack(spacing: MASpacing.sm) {
                        Button { comingSoon = "Reported content" } label: {
                            ListRow(title: "Reported content",
                                    detail: "\(overview.reportedQuestions) questions · \(overview.roomReports) room report",
                                    icon: "flag", tint: Color.ma.creativity, trailing: "Review")
                        }
                        Button { comingSoon = "User & role requests" } label: {
                            ListRow(title: "User & role requests",
                                    detail: "\(overview.creatorRequests) creator requests · \(overview.adminInvites) admin invitation",
                                    icon: "person.badge.key", tint: Color.ma.language, trailing: "Manage")
                        }
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Recent moderation", actionTitle: "Audit log") {
                        router.push(.activity)
                    }
                    VStack(spacing: MASpacing.sm) {
                        ForEach(model.recent) { AuditRow(entry: $0) }
                    }
                }
            } else {
                ProgressView("Loading overview…")
                    .frame(maxWidth: .infinity)
            }
        }
        .task { await model.load() }
        .alert(comingSoon ?? "", isPresented: Binding(
            get: { comingSoon != nil },
            set: { if !$0 { comingSoon = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("This section is coming soon.")
        }
    }
}

// One audit log line.
struct AuditRow: View {
    let entry: AuditEntry

    var body: some View {
        HStack(alignment: .top, spacing: MASpacing.md) {
            Image(systemName: "doc.text.magnifyingglass")
                .foregroundStyle(Color.ma.accent)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.action)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(entry.actor) · \(entry.date.formatted(.relative(presentation: .named)))")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text("Reason: \(entry.reason)")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
        }
        .padding(MASpacing.md)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Audit log

struct AuditLogView: View {
    @State private var entries: [AuditEntry] = []

    var body: some View {
        RoomScreen(navigationTitle: "Activity") {
            ScreenHeader(contextLabel: "Admin · Activity", title: "Moderation activity",
                         subtitle: "Every decision is saved with the reviewer, reason and time.")
            if entries.isEmpty {
                EmptyStateView(icon: "doc.text", title: "No activity yet")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(entries) { AuditRow(entry: $0) }
                }
            }
        }
        .task { entries = await MockReviewService.shared.auditLog() }
    }
}

#Preview("Admin dashboard · dark") {
    AdminTabs()
        .environment({
            let store = SessionStore()
            store.debugSignIn(as: SeedData.admin)
            return store
        }())
        .preferredColorScheme(.dark)
}

#Preview("Audit log · light") {
    NavigationStack { AuditLogView() }
        .preferredColorScheme(.light)
}
