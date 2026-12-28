//
//  AtlasStage.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// Shows Atlas and plays one act. It also breathes and blinks while nothing else happens.
struct AtlasActor: View {
    let act: AtlasAct?
    // A new number starts the act again.
    var actID = 0
    var size: CGFloat = 110
    var isAlive = true
    // Off where the words are already next to him.
    var showsBubble = true
    var onFinish: () -> Void = {}

    @ReducedMotion private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var pose = AtlasPose(face: .happy)
    @State private var isBlinking = false
    @State private var isBreathingIn = false
    @State private var bubble: String?

    // Nothing runs in the background, with reduced motion or while he sleeps.
    private var isMoving: Bool { isAlive && !reduceMotion && scenePhase == .active }

    private var shownPose: AtlasPose {
        var shown = pose
        shown.eyesClosed = isBlinking
        return shown
    }

    var body: some View {
        AtlasFigure(pose: shownPose, size: size)
            .scaleEffect(y: isBreathingIn ? 1.02 : 1, anchor: .bottom)
            // Only cut off at the bottom, so he can hide behind the edge.
            .mask { Rectangle().padding(.horizontal, -size).padding(.top, -size) }
            .overlay(alignment: .topLeading) {
                if let bubble {
                    SpeechBubble(text: bubble)
                        .fixedSize()
                        .transition(.scale(scale: 0.6, anchor: .bottomTrailing).combined(with: .opacity))
                        // Grows to the left, so it never leaves the screen.
                        .frame(width: 0, alignment: .trailing)
                        .offset(x: size * 0.14, y: -size * 0.1)
                }
            }
            .task(id: actID) { await play() }
            .task(id: actID) { await say() }
            .task(id: isMoving) { await blink() }
            .task(id: isMoving) { await breathe() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Atlas")
    }

    private func play() async {
        guard let act else { return }
        if reduceMotion {
            // Only his face changes.
            withFade { pose = AtlasPose(face: act.face) }
            try? await Task.sleep(for: .seconds(2))
        } else {
            await playMotion(act.steps) { pose = $0 }
        }
        guard !Task.isCancelled else { return }
        onFinish()
    }

    // The bubble is gone after about 2 seconds.
    private func say() async {
        guard showsBubble, let words = act?.bubble else {
            bubble = nil
            return
        }
        withFade { bubble = words }
        try? await Task.sleep(for: .seconds(2))
        guard !Task.isCancelled else { return }
        withFade { bubble = nil }
    }

    private func blink() async {
        while isMoving && !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2...6)))
            guard !Task.isCancelled else { break }
            withAnimation(.easeIn(duration: 0.07)) { isBlinking = true }
            try? await Task.sleep(for: .seconds(0.13))
            withAnimation(.easeOut(duration: 0.1)) { isBlinking = false }
        }
        isBlinking = false
    }

    private func breathe() async {
        while isMoving && !Task.isCancelled {
            withAnimation(.easeInOut(duration: 2.2)) { isBreathingIn.toggle() }
            try? await Task.sleep(for: .seconds(2.2))
        }
    }
}

// Atlas on Play home. Only this small view follows the director, so the page
// around him isn't drawn again when he moves.
struct AtlasStage: View {
    let name: String
    var size: CGFloat = 124
    @Environment(AtlasDirector.self) private var director: AtlasDirector?
    @Environment(\.scenePhase) private var scenePhase
    @ReducedMotion private var reduceMotion

    private var isAsleep: Bool { director?.isAsleep ?? false }
    private var isWaiting: Bool { scenePhase == .active && !isAsleep && !reduceMotion }

    var body: some View {
        Button {
            director?.tapped()
        } label: {
            AtlasActor(act: director?.act, actID: director?.actID ?? 0, size: size, isAlive: !isAsleep) {
                if let director { director.finished(director.actID) }
            }
        }
        .buttonStyle(.plain)
        .onAppear { director?.appeared(name: name) }
        .onDisappear { director?.disappeared() }
        // Checks once a second if it's time for a funny move. Stops when he sleeps.
        .task(id: isWaiting) {
            while isWaiting && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                director?.tick()
            }
        }
        .accessibilityLabel("Atlas")
    }
}

// A small bubble with a few words. It's only decoration for VoiceOver.
struct SpeechBubble: View {
    let text: String

    var body: some View {
        Text(text)
            .font(MAFont.rowTitle)
            .foregroundStyle(Color.ma.textPrimary)
            .lineLimit(1)
            .padding(.horizontal, MASpacing.md)
            .padding(.vertical, 7)
            .background(Color.ma.bgSurface, in: UnevenRoundedRectangle(topLeadingRadius: 14, bottomLeadingRadius: 14, bottomTrailingRadius: 3, topTrailingRadius: 14, style: .continuous))
            .accessibilityHidden(true)
    }
}

#Preview("All acts · dark") {
    @Previewable @State var id = 0
    let acts = AtlasAct.idleMoves + AtlasAct.tapReactions + [.okayOkay, .hello("Alex"), .celebrate, .win, .loss, .nothingFound, .offline, .online, .listen]
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 110))], spacing: 50) {
            ForEach(acts, id: \.self) { AtlasActor(act: $0, actID: id, size: 90) }
        }
        .padding(.vertical, 60)
        Button("Play again") { id += 1 }
    }
    .maScreenBackground()
    .preferredColorScheme(.dark)
}
