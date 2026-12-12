//
//  JoinRoomCodeView.swift
//  MindArena
//
//  Created by Ali Hussain on 04/12/2026.
//

import SwiftUI

// Checks a 6-character room code and reports why it failed.
@MainActor
@Observable
final class JoinRoomViewModel {
    var code = "" {
        didSet {
            // Codes are 6 uppercase letters/numbers, so tidy up whatever was typed.
            let cleaned = String(code.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
            if cleaned != code { code = cleaned }
            if error != nil { error = nil }
        }
    }
    private(set) var error: RoomJoinError?
    private(set) var isJoining = false
    var joinedRoom: GameRoom?

    private let service: RoomServiceProtocol

    init(service: RoomServiceProtocol? = nil) {
        self.service = service ?? FirestoreRoomService()
    }

    var canJoin: Bool { code.count == 6 && !isJoining }

    func join() async {
        guard canJoin else { return }
        isJoining = true
        defer { isJoining = false }
        do {
            joinedRoom = try await service.room(withCode: code)
        } catch let joinError as RoomJoinError {
            error = joinError
        } catch {
            self.error = .notFound
        }
    }
}

struct JoinRoomCodeView: View {
    @State private var model = JoinRoomViewModel()

    var body: some View {
        @Bindable var model = model
        RoomScreen(navigationTitle: "Room code") {
            ScreenHeader(contextLabel: model.error == nil ? "Player · Room code" : "Player · Room access",
                         title: model.error == nil ? "Join with a code" : "Let's check that code",
                         subtitle: model.error == nil
                            ? "Got a room code? Enter the 6-character code from your host."
                            : nil)

            if let error = model.error {
                errorCard(error)
            }

            VStack(alignment: .leading, spacing: MASpacing.md) {
                MATextField(title: "Room code", text: $model.code,
                            placeholder: "e.g. MIND42", icon: "number")
                    .submitLabel(.join)
                    .onSubmit { Task { await model.join() } }

                Text("Use MIND42 for this test session.")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)

                PrimaryButton(model.isJoining ? "Joining…" : "Join room",
                              icon: "arrow.right.circle",
                              isEnabled: model.canJoin) {
                    Task { await model.join() }
                }
            }

            InfoNote(text: "Other room states — Full: wait for a free spot. Already started: reconnect only if you were in the room. Closed: ask the host for a new code.",
                     icon: "questionmark.circle")
        }
        .navigationDestination(item: $model.joinedRoom) { room in
            RoomLobbyView(room: room)
        }
    }

    private func errorCard(_ error: RoomJoinError) -> some View {
        CardView(fill: Color.ma.bgSurface) {
            HStack(alignment: .top, spacing: MASpacing.md) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title3)
                    .foregroundStyle(Color.ma.textError)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: MASpacing.xs) {
                    Text(error.errorDescription ?? "")
                        .font(MAFont.rowTitle)
                        .foregroundStyle(Color.ma.textPrimary)
                    Text("\(error.advice) Your code has been kept so you can fix it.")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textMuted)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Join code · dark") {
    NavigationStack { JoinRoomCodeView() }
        .environment(SessionStore())
        .preferredColorScheme(.dark)
}

#Preview("Join code · light") {
    NavigationStack { JoinRoomCodeView() }
        .environment(SessionStore())
        .preferredColorScheme(.light)
}
