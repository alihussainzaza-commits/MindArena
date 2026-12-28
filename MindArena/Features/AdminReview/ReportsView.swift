//
//  ReportsView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 28/12/2026.
//

import SwiftUI

// Questions players reported from their answer review.
struct ReportsView: View {
    @Environment(SessionStore.self) private var session: SessionStore?
    @State private var reports: [QuestionReport] = []
    @State private var isLoading = true
    @State private var hasFailed = false

    private let service: ReviewServiceProtocol = FirestoreReviewService()

    var body: some View {
        RoomScreen(navigationTitle: "Reports") {
            ScreenHeader(contextLabel: "Admin · Reports", title: "Reported questions",
                         subtitle: "Check the question in its quiz, then close the report.")
            if isLoading {
                ProgressView("Loading reports…").frame(maxWidth: .infinity)
            } else if reports.isEmpty {
                EmptyStateView(icon: "flag", title: "No open reports",
                               message: "Problems that players find in questions show up here.")
            } else {
                VStack(spacing: MASpacing.md) {
                    ForEach(reports) { card($0) }
                }
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .alert("The report couldn't be closed", isPresented: $hasFailed) {
            Button("OK") {}
        } message: {
            Text("Check your connection and try again.")
        }
    }

    private func card(_ report: QuestionReport) -> some View {
        CardView(fill: Color.ma.bgSurface) {
            VStack(alignment: .leading, spacing: MASpacing.sm) {
                Label(report.reason, systemImage: "flag.fill")
                    .font(MAFont.caption.weight(.semibold))
                    .foregroundStyle(Color.ma.textWarning)
                Text(report.question)
                    .font(MAFont.rowTitle)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("Saved answer: \(report.answer)")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textPrimary)
                Text("\(report.quizTitle) · \(report.reporterName) · \(report.date.formatted(.relative(presentation: .named)))")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                SecondaryButton("Close report", icon: "checkmark") { Task { await close(report) } }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func load() async {
        reports = await service.openReports()
        isLoading = false
    }

    private func close(_ report: QuestionReport) async {
        do {
            try await service.closeReport(report, by: session?.currentUser?.displayName ?? "Admin")
            reports.removeAll { $0.id == report.id }
        } catch {
            hasFailed = true
        }
    }
}

#Preview("Reports · light") {
    NavigationStack { ReportsView() }
        .preferredColorScheme(.light)
}
