//
//  NotificationCentreView.swift
//  MindArena
//
//  Created by Abdullah Abuhassira on 04/12/2026.
//

import SwiftUI

@MainActor
@Observable
final class NotificationCentreViewModel {
    let role: UserRole
    private(set) var items: [AppNotification] = []
    private(set) var isLoading = true

    private let service: NotificationServiceProtocol

    init(role: UserRole, service: NotificationServiceProtocol? = nil) {
        self.role = role
        self.service = service ?? FirestoreNotificationService()
    }

    var unreadCount: Int { items.filter { !$0.isRead }.count }

    var intro: String {
        switch role {
        case .player, .guest: "Achievements, room invitations and tournament reminders."
        case .quizCreator: "Review results for your quizzes."
        case .challengeHost: "Registrations and quiz submissions for your events."
        case .admin: "Review queue and reports."
        }
    }

    func load() async {
        items = await service.notifications(for: role)
        isLoading = false
    }

    func markAllRead() async {
        await service.markAllRead(for: role)
        await load()
    }

    func open(_ item: AppNotification) async {
        await service.markRead(item.id)
        await load()
    }
}

struct NotificationCentreView: View {
    @State private var model: NotificationCentreViewModel

    init(role: UserRole) {
        _model = State(initialValue: NotificationCentreViewModel(role: role))
    }

    var body: some View {
        RoomScreen(navigationTitle: "Notifications") {
            ScreenHeader(contextLabel: "\(model.role.displayName) · Notifications",
                         title: model.unreadCount == 0 ? "You're up to date" : "Your latest updates",
                         subtitle: model.intro)

            if model.isLoading {
                ProgressView("Loading notifications…")
                    .frame(maxWidth: .infinity)
            } else if model.items.isEmpty {
                EmptyStateView(icon: "bell.slash", title: "No notifications",
                               message: "New updates will show up here.")
            } else {
                if model.unreadCount > 0 {
                    HStack {
                        Text("\(model.unreadCount) unread")
                            .font(MAFont.caption.weight(.semibold))
                            .foregroundStyle(Color.ma.textMuted)
                        Spacer()
                        TextLink("Mark all as read") {
                            Task { await model.markAllRead() }
                        }
                    }
                }
                VStack(spacing: MASpacing.sm) {
                    ForEach(model.items) { item in
                        Button {
                            Task { await model.open(item) }
                        } label: {
                            NotificationRow(item: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            InfoNote(text: "Only updates relevant to your verified role are shown.", icon: "lock")
        }
        .task { await model.load() }
        .refreshable { await model.load() }
    }
}

// One notification. Unread items show a "New" label as well as a dot, so it isn't only colour.
private struct NotificationRow: View {
    let item: AppNotification

    var body: some View {
        HStack(alignment: .top, spacing: MASpacing.md) {
            Image(systemName: item.icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.ma.textOnPrimary)
                .frame(width: MASize.iconTile, height: MASize.iconTile)
                .background(Color.ma.accent)
                .clipShape(RoundedRectangle(cornerRadius: MARadius.tile, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(item.title)
                        .font(item.isRead ? MAFont.rowTitle : MAFont.rowTitle.weight(.bold))
                        .foregroundStyle(Color.ma.textPrimary)
                    if !item.isRead {
                        Text("New")
                            .font(MAFont.contextLabel)
                            .foregroundStyle(Color.ma.textOnPrimary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.ma.primary)
                            .clipShape(Capsule())
                    }
                }
                Text(item.body)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
                Text(item.date.formatted(.relative(presentation: .named)))
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
            Spacer()
        }
        .padding(MASpacing.md)
        .background(item.isRead ? Color.ma.bgSurface : Color.ma.bgSelected)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(item.isRead ? Color.ma.borderInk : Color.ma.primary, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityValue(item.isRead ? "Read" : "Unread")
    }
}

#Preview("Notifications · player · dark") {
    NavigationStack { NotificationCentreView(role: .player) }
        .preferredColorScheme(.dark)
}

#Preview("Notifications · host · light") {
    NavigationStack { NotificationCentreView(role: .challengeHost) }
        .preferredColorScheme(.light)
}
