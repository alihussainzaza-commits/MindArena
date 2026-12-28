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
        self.service = service ?? FirestoreReviewService()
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

    private var adminName: String { session.currentUser?.displayName ?? SeedData.admin.displayName }

    var body: some View {
        RoomScreen(navigationTitle: "Review") {
            ScreenHeader(title: "Overview")

            if let overview = model.overview {
                AdaptiveStack {
                    MetricTile(value: "\(overview.toReview)", label: "To review", icon: "tray.full")
                    MetricTile(value: "\(overview.reports)", label: "Reports", icon: "flag")
                    MetricTile(value: "\(overview.roleRequests)", label: "Role requests", icon: "person.badge.key")
                }

                CardView {
                    VStack(alignment: .leading, spacing: MASpacing.md) {
                        Text("Review queue")
                            .font(MAFont.section)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text("\(overview.creatorQuestions) from creators, \(overview.aiDrafts) from AI")
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                        PrimaryButton("Review", icon: "checkmark.shield") {
                            router.push(.queue)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "To do")
                    VStack(spacing: MASpacing.sm) {
                        NavigationLink { ReportsView() } label: {
                            ListRow(title: "Reports",
                                    detail: overview.reports == 1 ? "1 open report" : "\(overview.reports) open reports",
                                    icon: "flag", tint: Color.ma.creativity, trailing: "Review")
                        }
                        NavigationLink { RoleRequestsView() } label: {
                            ListRow(title: "Role requests",
                                    detail: overview.roleRequests == 1 ? "1 request waiting" : "\(overview.roleRequests) requests waiting",
                                    icon: "person.badge.key", tint: Color.ma.language, trailing: "Manage")
                        }
                    }
                    .buttonStyle(.pressable)
                }

                VStack(alignment: .leading, spacing: MASpacing.md) {
                    RoomSectionHeader(title: "Activity", actionTitle: "View all") {
                        router.push(.activity)
                    }
                    VStack(spacing: MASpacing.sm) {
                        ForEach(model.recent) { AuditRow(entry: $0) }
                    }
                }
            } else {
                LoadingView()
            }
        }
        .task { await model.load() }
    }
}

// One audit log line.
struct AuditRow: View {
    let entry: AuditEntry

    var body: some View {
        HStack(alignment: .top, spacing: MASpacing.md) {
            Image(systemName: "doc.text.magnifyingglass")
                .foregroundStyle(Color.ma.highlight)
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
        .cardSurface(Color.ma.bgSurface, radius: MARadius.md)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Audit log

struct AuditLogView: View {
    @State private var entries: [AuditEntry] = []
    @State private var isLoading = true

    var body: some View {
        RoomScreen(navigationTitle: "Activity") {
            ScreenHeader(title: "Activity")
            if isLoading {
                LoadingView()
            } else if entries.isEmpty {
                EmptyStateView(icon: "doc.text", title: "No activity yet")
            } else {
                VStack(spacing: MASpacing.sm) {
                    ForEach(entries) { AuditRow(entry: $0) }
                }
            }
        }
        .task {
            entries = await FirestoreReviewService().auditLog()
            isLoading = false
        }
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
