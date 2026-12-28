//
//  RoleRequestsView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 11/12/2026.
//

import SwiftUI
import FirebaseCore

// Loads the pending creator/host requests and lets the admin decide.
@MainActor
@Observable
final class RoleRequestsViewModel {
    private(set) var requests: [RoleRequest] = []
    private(set) var admins: [AdminMember] = []
    private(set) var isLoading = false
    private(set) var busyRequestID: String?
    var message: String?
    var errorMessage: String?

    private let service: RoleRequestServiceProtocol

    init(service: RoleRequestServiceProtocol? = nil) {
        // Previews have no Firebase, so they use the sample requests.
        self.service = service ?? (FirebaseApp.app() != nil
            ? FirestoreRoleRequestService() : MockRoleRequestService())
    }

    func load() async {
        isLoading = true
        do {
            requests = try await service.pendingRequests()
            admins = try await service.admins()
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load requests. Pull to try again."
        }
        isLoading = false
    }

    func decide(_ request: RoleRequest, approve: Bool, admin: AppUser?) async {
        // Checked here too, not only by hiding the screen.
        guard let admin, admin.role == .admin else {
            errorMessage = "Only admins can review role requests."
            return
        }
        busyRequestID = request.id
        do {
            if approve {
                try await service.approve(request, by: admin)
                message = "\(request.displayName) is now a \(request.requestedRole.displayName)."
            } else {
                try await service.decline(request, by: admin)
                message = "\(request.displayName)'s request was declined."
            }
            requests.removeAll { $0.id == request.id }
            errorMessage = nil
        } catch let error as RoleRequestError {
            message = nil
            errorMessage = error.localizedDescription
        } catch {
            message = nil
            errorMessage = "Couldn't save it. Try again."
        }
        busyRequestID = nil
    }
}

// Admin screen "Users & roles": approve or decline creator and host requests.
struct RoleRequestsView: View {
    @Environment(SessionStore.self) private var session
    @State private var model: RoleRequestsViewModel

    init(model: RoleRequestsViewModel? = nil) {
        _model = State(initialValue: model ?? RoleRequestsViewModel())
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MASpacing.lg) {
                ScreenHeader(title: "Users & roles")

                if let message = model.message {
                    Label(message, systemImage: "checkmark.circle.fill")
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textCorrect)
                }
                if let error = model.errorMessage {
                    Label(error, systemImage: "xmark.circle.fill")
                        .font(MAFont.caption.weight(.medium))
                        .foregroundStyle(Color.ma.textError)
                }

                requestsSection
                adminsSection

                InfoNote(text: "Admins are invite-only.",
                         icon: "lock")
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.top, MASpacing.xs)
            .padding(.bottom, MASpacing.xl)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .maScreenBackground()
        .screenTitle("Users & roles")
        .refreshable { await model.load() }
        .task { await model.load() }
    }

    // MARK: Sections

    @ViewBuilder
    private var requestsSection: some View {
        VStack(alignment: .leading, spacing: MASpacing.md) {
            Text("Requests")
                .font(MAFont.section)
                .foregroundStyle(Color.ma.textPrimary)

            if model.isLoading && model.requests.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if model.requests.isEmpty {
                EmptyStateView(icon: "person.badge.key",
                               title: "No requests waiting",
                               message: "You're done.")
            } else {
                ForEach(model.requests) { request in
                    requestCard(request)
                }
            }
        }
    }

    private func requestCard(_ request: RoleRequest) -> some View {
        let isBusy = model.busyRequestID == request.id
        let roleName = request.requestedRole == .quizCreator ? "creator" : "host"
        return CardView {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                HStack(spacing: MASpacing.md) {
                    AvatarInitials(name: request.displayName, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(roleName.capitalized) request · \(request.displayName)")
                            .font(MAFont.rowTitle)
                            .foregroundStyle(Color.ma.textPrimary)
                        Text(request.requestedRole.displayName)
                            .font(MAFont.caption)
                            .foregroundStyle(Color.ma.textMuted)
                        if !request.email.isEmpty {
                            Text(request.email)
                                .font(MAFont.caption)
                                .foregroundStyle(Color.ma.textMuted)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)

                PrimaryButton(isBusy ? "Saving…" : "Approve",
                              icon: "checkmark", isEnabled: !isBusy) {
                    Task { await model.decide(request, approve: true, admin: session.currentUser) }
                }
                SecondaryButton("Decline", icon: "xmark") {
                    Task { await model.decide(request, approve: false, admin: session.currentUser) }
                }
                .disabled(isBusy)
            }
        }
    }

    @ViewBuilder
    private var adminsSection: some View {
        if !model.admins.isEmpty {
            VStack(alignment: .leading, spacing: MASpacing.md) {
                Text("Admins")
                    .font(MAFont.section)
                    .foregroundStyle(Color.ma.textPrimary)
                // Not tappable, so a plain card instead of a ListRow with a chevron.
                ForEach(model.admins) { admin in
                    CardView {
                        HStack(spacing: MASpacing.md) {
                            Image(systemName: "checkmark.shield")
                                .foregroundStyle(Color.ma.textOnPrimary)
                                .frame(width: 40, height: 40)
                                .background(Color.ma.language, in: RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(admin.displayName)
                                    .font(MAFont.rowTitle)
                                    .foregroundStyle(Color.ma.textPrimary)
                                Text("Admin")
                                    .font(MAFont.caption)
                                    .foregroundStyle(Color.ma.textMuted)
                            }
                            Spacer(minLength: 0)
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

#Preview("Users & roles · dark") {
    NavigationStack {
        RoleRequestsView(model: RoleRequestsViewModel(service: MockRoleRequestService()))
    }
    .environment({
        let store = SessionStore()
        store.debugSignIn(as: SeedData.admin)
        return store
    }())
    .preferredColorScheme(.dark)
}

#Preview("Users & roles · light") {
    NavigationStack {
        RoleRequestsView(model: RoleRequestsViewModel(service: MockRoleRequestService()))
    }
    .environment({
        let store = SessionStore()
        store.debugSignIn(as: SeedData.admin)
        return store
    }())
    .preferredColorScheme(.light)
}
