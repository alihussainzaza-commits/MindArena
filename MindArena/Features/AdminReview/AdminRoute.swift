//
//  AdminRoute.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

// Screens in the admin review flow.
enum AdminRoute: Hashable {
    case queue
    case question(ReviewQuestion)
    case approved(ReviewQuestion)
    case rejected(ReviewQuestion)
    case activity
}

// The admin's navigation path, so outcome screens can jump back to the queue.
@MainActor
@Observable
final class AdminRouter {
    var path: [AdminRoute] = []

    func push(_ route: AdminRoute) {
        path.append(route)
    }

    func replaceTop(with route: AdminRoute) {
        if !path.isEmpty { path.removeLast() }
        path.append(route)
    }

    // Goes back to the queue screen, or to the dashboard if the queue isn't open.
    func backToQueue() {
        if let index = path.firstIndex(of: .queue) {
            path.removeSubrange((index + 1)...)
        } else {
            path = [.queue]
        }
    }
}

extension View {
    func adminDestinations() -> some View {
        navigationDestination(for: AdminRoute.self) { route in
            switch route {
            case .queue: AdminReviewQueueView()
            case .question(let question): QuestionReviewView(question: question)
            case .approved(let question): QuestionApprovedView(question: question)
            case .rejected(let question): QuestionRejectedView(question: question)
            case .activity: AuditLogView()
            }
        }
    }
}

// The Admin's tab bar: Review · Reports · Activity · Rooms · Profile.
struct AdminTabs: View {
    @State private var reviewRouter = AdminRouter()
    @State private var activityRouter = AdminRouter()
    @State private var roomsRouter = HostRouter()

    var body: some View {
        MATabView([
            MATab("Review", icon: "checkmark.shield", goToStart: { reviewRouter.path.removeAll() }) {
                NavigationStack(path: $reviewRouter.path) {
                    AdminDashboardView().adminDestinations()
                }
                .environment(reviewRouter)
            },
            MATab("Reports", icon: "flag") {
                NavigationStack { ReportsView() }
            },
            MATab("Activity", icon: "chart.bar", goToStart: { activityRouter.path.removeAll() }) {
                NavigationStack(path: $activityRouter.path) {
                    AuditLogView().adminDestinations()
                }
                .environment(activityRouter)
            },
            // The same screens as a host, so the admin can run demo rooms with fake players.
            MATab("Rooms", icon: "square.grid.2x2", goToStart: { roomsRouter.popToRoot() }) {
                NavigationStack(path: $roomsRouter.path) {
                    HostDashboardView().hostDestinations()
                }
                .environment(roomsRouter)
            },
            MATab("Profile", icon: "person") {
                NavigationStack { ProfileView(role: .admin) }
            }
        ])
    }
}
