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
    // While a finger holds him, this is used instead of his own pose.
    var heldPose: AtlasPose?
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
        if let heldPose { return heldPose }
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
        guard let act else {
            // Stopped halfway, so he goes back to standing still.
            withAnimation(.spring(duration: 0.3)) { pose = AtlasPose(face: .happy) }
            return
        }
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

    // Where the finger has moved him, nil when nobody holds him.
    @State private var tracker: DragTracker?
    // iOS sets this back to false when the drag ends, also when it is cancelled.
    @GestureState private var isHolding = false

    private var isAsleep: Bool { director?.isAsleep ?? false }
    // While he is held the seconds count too, because he can get comfy.
    private var isWaiting: Bool { scenePhase == .active && (tracker != nil || !isAsleep && !reduceMotion) }

    var body: some View {
        AtlasActor(act: director?.act, actID: director?.actID ?? 0, size: size, isAlive: !isAsleep,
                   heldPose: tracker?.pose(size: size, reduceMotion: reduceMotion)) {
            if let director { director.finished(director.actID) }
        }
        .contentShape(Rectangle())
        .onTapGesture { director?.tapped() }
        .gesture(hold)
        // Feels like picking something up.
        .sensoryFeedback(.impact(weight: .light), trigger: tracker == nil)
        // onEnded isn't called when a call, the Home button or another tab stops the drag.
        .onChange(of: isHolding) { _, isHolding in
            if !isHolding { drop() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { drop() }
            if phase == .background { director?.leftApp() }
            if phase == .active { director?.cameBack() }
        }
        // The loading screen brings its own Atlas, so there's never two.
        .opacity(director?.isBehindSplash == true ? 0 : 1)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { director?.place = $0 }
        .onAppear { director?.appeared(name: name) }
        .onDisappear {
            tracker = nil
            director?.disappeared()
        }
        // Checks once a second if it's time for a funny move. Stops when he sleeps.
        .task(id: isWaiting) {
            while isWaiting && !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                director?.tick()
                withAnimation(.spring(duration: 0.6)) { tracker?.rest() }
            }
        }
        .accessibilityLabel("Atlas")
        .accessibilityAddTraits(.isButton)
    }

    // Hold him for a moment, then he follows the finger. A quick swipe still scrolls the page.
    private var hold: some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($isHolding) { value, isHolding, _ in
                if case .second(true, _) = value { isHolding = true }
            }
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if tracker == nil {
                    director?.grabbed()
                    withAnimation(.spring(duration: 0.25)) { tracker = DragTracker() }
                }
                guard let drag else { return }
                withAnimation(.interactiveSpring(duration: 0.12)) { tracker?.move(to: drag.translation) }
            }
            .onEnded { _ in letGo() }
    }

    private func letGo() {
        guard let move = tracker?.kindWhenReleased() else { return }
        withAnimation(.spring(duration: 0.3)) { tracker = nil }
        director?.released(after: move)
    }

    // After a normal end the tracker is already gone and this does nothing.
    private func drop() {
        guard tracker != nil else { return }
        withAnimation(.spring(duration: 0.3)) { tracker = nil }
        director?.dropped()
    }
}

// Atlas after a game. He reacts differently every time.
struct AtlasReaction: View {
    let outcome: GameOutcome
    var size: CGFloat = 130
    // Off when another Atlas on the page is already celebrating.
    var isActive = true
    @Environment(AtlasDirector.self) private var director: AtlasDirector?
    @State private var act: AtlasAct?

    var body: some View {
        AtlasActor(act: act, actID: act == nil ? 0 : 1, size: size, showsBubble: false)
            .onAppear {
                guard isActive, act == nil else { return }
                act = director?.reaction(to: outcome) ?? outcome.reactions.first
            }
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
    let acts = AtlasAct.idleMoves + AtlasAct.tapReactions + [.okayOkay, .landing, .yoyo, .whirl, .tickled, .thrown, .putMeBack, .welcomeBack, .hello("Alex"), .arrival, .celebrate, .nothingFound, .offline, .online, .listen]
        + AtlasAct.winReactions + AtlasAct.lossReactions + AtlasAct.beatenReactions + AtlasAct.botWinReactions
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
