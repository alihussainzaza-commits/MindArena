//
//  LeaveGameSheet.swift
//  MindArena
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import SwiftUI

// Asks before a running game is closed, so one wrong tap doesn't end the match.
// The game keeps running behind it, and swiping it down means "keep playing".
struct LeaveGameSheet: View {
    let title: String
    let message: String
    var leaveTitle = "Leave"
    let onLeave: () -> Void

    @Environment(\.dismiss) private var dismiss
    @ReducedMotion private var reduceMotion
    @State private var isIn = false
    @State private var isHappy = false
    @State private var isClosing = false

    // Sad: head down, arms hanging. Happy for a moment when the player stays.
    private var pose: AtlasPose {
        isHappy
            ? AtlasPose(face: .happy, leftArm: 140, rightArm: 140)
            : AtlasPose(face: .defeated, look: CGSize(width: 0, height: 0.6), leftArm: 6, rightArm: 6,
                        headTilt: -8, headDrop: 3)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: MASpacing.lg) {
                AtlasFigure(pose: pose, size: 92)
                    .frame(height: 120)
                    .scaleEffect(isIn || reduceMotion ? 1 : 0.5, anchor: .bottom)
                    .opacity(isIn ? 1 : 0)
                    .accessibilityHidden(true)

                VStack(spacing: MASpacing.sm) {
                    Text(title)
                        .font(MAFont.section)
                        .foregroundStyle(Color.ma.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(MAFont.body)
                        .foregroundStyle(Color.ma.textMuted)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: MASpacing.sm) {
                    PrimaryButton("Keep playing", icon: "play.fill", action: keepPlaying)
                    Button(role: .destructive) {
                        guard !isClosing else { return }
                        isClosing = true
                        onLeave()
                        dismiss()
                    } label: {
                        ButtonLabel(title: leaveTitle, icon: "rectangle.portrait.and.arrow.forward", style: .destructive)
                    }
                    .buttonStyle(.pressable)
                }
            }
            .padding(.horizontal, MASpacing.page)
            .padding(.vertical, MASpacing.lg)
            .frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .maScreenBackground()
        .presentationDetents([.medium, .large])
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.4, bounce: 0.45).delay(0.1)) {
                isIn = true
            }
        }
    }

    // A live room marks the player as left, and they keep their points in the standings.
    static func liveRoomMessage(isLive: Bool) -> String {
        isLive ? "You can't come back to this game. Your points so far still count."
               : "This match won't be saved."
    }

    // Atlas cheers up for a moment, then the sheet closes.
    private func keepPlaying() {
        guard !isClosing else { return }
        isClosing = true
        guard !reduceMotion else {
            dismiss()
            return
        }
        withAnimation(.spring(duration: 0.3, bounce: 0.4)) { isHappy = true }
        Task {
            try? await Task.sleep(for: .seconds(0.35))
            dismiss()
        }
    }
}

// Shows the leave sheet. It closes by itself when the game ends, so the results show as normal.
private struct LeaveGameConfirmation: ViewModifier {
    @Binding var isPresented: Bool
    let isActive: Bool
    let title: String
    let message: String
    let leaveTitle: String
    let onLeave: () -> Void
    // Leaving waits until the sheet is gone, so two screens don't close at once.
    @State private var leaves = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: {
                guard leaves else { return }
                leaves = false
                onLeave()
            }) {
                LeaveGameSheet(title: title, message: message, leaveTitle: leaveTitle) { leaves = true }
            }
            .onChange(of: isActive) { _, active in
                if !active { isPresented = false }
            }
    }
}

// Replaces the back button (and back swipe) while a game runs, so leaving asks first.
private struct AsksBeforeGoingBack: ViewModifier {
    let isActive: Bool
    let title: String
    let message: String
    @Environment(\.dismiss) private var dismiss
    @State private var isAsking = false

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(isActive)
            .toolbar {
                if isActive {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Back", systemImage: "chevron.left") { isAsking = true }
                    }
                }
            }
            .leaveGameSheet(isPresented: $isAsking, isActive: isActive, title: title, message: message) {
                dismiss()
            }
    }
}

extension View {
    func leaveGameSheet(isPresented: Binding<Bool>, isActive: Bool, title: String, message: String,
                        leaveTitle: String = "Leave", onLeave: @escaping () -> Void) -> some View {
        modifier(LeaveGameConfirmation(isPresented: isPresented, isActive: isActive, title: title,
                                       message: message, leaveTitle: leaveTitle, onLeave: onLeave))
    }

    func asksBeforeGoingBack(isActive: Bool, title: String, message: String) -> some View {
        modifier(AsksBeforeGoingBack(isActive: isActive, title: title, message: message))
    }
}

#Preview("Leave sheet · dark") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            LeaveGameSheet(title: "Leave the match?", message: "This match won't be saved.") {}
        }
        .preferredColorScheme(.dark)
}
