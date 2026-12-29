//
//  SplashView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// The loading screen. Its first frame is the same picture as the launch image, so it
// looks like iOS never stopped: then Atlas hops, the name pops up and the dots bounce.
// At the end he flies to his place on Play home.
struct SplashView: View {
    // True when the app knows which screen comes next.
    let isReady: Bool
    // Where Atlas stands on Play home, nil when another screen comes first.
    let atlasPlace: () -> CGRect?
    // Atlas stands still, a good moment to make the next screen.
    let onLanded: () -> Void
    // True when the splash should fade out, false when it's already gone.
    let onFinish: (Bool) -> Void

    // How Atlas looks at one moment.
    private struct Pose {
        var y = 0.0
        var squash = 1.0
        var tilt = 0.0
        var isWinking = false
    }

    // Long enough to see the hop and the name.
    static let shortest = 1.8
    private static let hopEnd = 1.65
    private static let flight = 0.6

    // His head is 95% of its logo size in the figure, so this makes it exactly the logo.
    private static let atlasSize = 230 / 0.95
    // Puts the head in the same place as on the launch image.
    private static let atlasY = 43 / 0.95 - 6
    // The bottom of his head, he tilts and squashes around it.
    private static let chin = UnitPoint(x: 0.5, y: 0.66)

    @ReducedMotion private var reduceMotion
    @State private var pose = Pose()
    @State private var start = Date.now
    @State private var showsName = false
    @State private var isLeaving = false
    @State private var target: CGRect?

    var body: some View {
        GeometryReader { geo in
            let screen = geo.frame(in: .global)
            // How far his place is from the middle of the screen.
            let way = target.map { CGSize(width: $0.midX - screen.midX, height: $0.midY - screen.midY) } ?? .zero
            ZStack {
                background(size: hypot(screen.width, screen.height), way: way)
                atlas(way: way)
                Group {
                    name.offset(y: 201)
                    if !reduceMotion { dots.offset(y: 257) }
                }
                .opacity(isLeaving ? 0 : 1)
                .animation(.easeOut(duration: 0.18), value: isLeaving)
            }
            .frame(width: screen.width, height: screen.height)
        }
        .ignoresSafeArea()
        // The same colours in every theme.
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("MindArena, loading")
        .onAppear {
            start = .now
            showsName = true
        }
        .task(id: isLeaving) { await play() }
        .task(id: isReady) { await leave() }
    }

    // The cream colour is one big circle. It shrinks into Atlas's place, or into the middle.
    private func background(size: Double, way: CGSize) -> some View {
        ZStack {
            Circle().fill(Color.ma.cream).frame(width: size, height: size)
                .scaleEffect(isLeaving ? 0.001 : 1)
            Circle().fill(Color.ma.splashGlow).frame(width: 300, height: 300)
                .scaleEffect(isLeaving ? 0.001 : 1)
        }
        .offset(isLeaving ? way : .zero)
    }

    // One Atlas the whole way. His body comes out while he flies.
    private func atlas(way: CGSize) -> some View {
        let isFlying = isLeaving && target != nil
        return AtlasFigure(pose: AtlasPose(face: isFlying ? .happy : pose.isWinking ? .wink : .bright),
                           size: Self.atlasSize, bodyGrowth: isFlying ? 1 : 0)
            .environment(\.isOnDarkHeader, isFlying)
            .rotationEffect(.degrees(pose.tilt), anchor: Self.chin)
            .scaleEffect(x: 2 - pose.squash, y: pose.squash, anchor: Self.chin)
            .offset(y: pose.y)
            .modifier(AtlasFlight(progress: isFlying ? 1 : 0,
                                  from: CGSize(width: 0, height: Self.atlasY),
                                  to: way,
                                  endScale: target.map { $0.height / Self.atlasSize } ?? 1))
            // Gone quickly, because the welcome page has its own Atlas.
            .animation(.easeOut(duration: 0.22)) { $0.opacity(isLeaving && target == nil ? 0 : 1) }
    }

    // The letters come one after another.
    private var name: some View {
        HStack(spacing: 0) {
            ForEach(Array("MindArena".enumerated()), id: \.offset) { index, letter in
                Text(String(letter))
                    .offset(y: showsName || reduceMotion ? 0 : 22)
                    .opacity(showsName || reduceMotion ? 1 : 0)
                    .animation(.spring(duration: 0.4, bounce: 0.45).delay(0.95 + Double(index) * 0.05), value: showsName)
            }
        }
        .font(MAFont.wordmark())
        .foregroundStyle(Color.ma.textOnPrimary)
        .fixedSize()
    }

    // Five dots in the category colours, bouncing in a wave.
    private var dots: some View {
        let colors = [Color.ma.reasoning, Color.ma.memory, Color.ma.creativity, Color.ma.language, Color.ma.general]
        return TimelineView(.animation) { time in
            let seconds = time.date.timeIntervalSince(start) - 1.7
            HStack(spacing: 11) {
                ForEach(colors.indices, id: \.self) { index in
                    let wave = sin((seconds / 0.9 - Double(index) * 0.13) * 2 * .pi)
                    Circle().fill(colors[index]).frame(width: 13, height: 13)
                        .offset(y: -13 * max(0, wave))
                }
            }
            .opacity(min(max(seconds / 0.2, 0), 1))
        }
    }

    // Waits for the hop, lets the next screen be made and then goes to it.
    private func leave() async {
        guard isReady else { return }
        guard !reduceMotion else {
            onLanded()
            try? await Task.sleep(for: .seconds(0.1))
            onFinish(true)
            return
        }
        await wait(until: Self.hopEnd)
        onLanded()
        // The new screen needs a moment to put everything in its place.
        try? await Task.sleep(for: .seconds(0.12))
        await wait(until: Self.shortest)
        guard !Task.isCancelled else { return }
        target = atlasPlace()
        withAnimation(.easeInOut(duration: Self.flight)) {
            isLeaving = true
            // Stands straight for the flight.
            pose = Pose()
        }
        try? await Task.sleep(for: .seconds(Self.flight + 0.03))
        onFinish(false)
    }

    private func wait(until seconds: Double) async {
        let left = seconds - Date.now.timeIntervalSince(start)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
    }

    // A wink that comes just too late doesn't disturb the flight.
    private func move(to next: Pose) {
        if !isLeaving { pose = next }
    }

    // The hop, and then a wink now and again while it's still loading.
    private func play() async {
        guard !reduceMotion, !isLeaving else { return }
        try? await Task.sleep(for: .seconds(0.3))
        await playMotion([
            MotionStep(Pose(squash: 0.85), 0.2, .easeOut(duration: 0.18)),
            MotionStep(Pose(y: -58, squash: 1.06), 0.32, .easeOut(duration: 0.32)),
            MotionStep(Pose(squash: 1.03), 0.18, .easeIn(duration: 0.18)),
            MotionStep(Pose(squash: 0.84), 0.13, .easeOut(duration: 0.12)),
            MotionStep(Pose(y: -11, squash: 1.04), 0.2, .easeOut(duration: 0.2)),
            MotionStep(Pose(), 0.77, .spring(duration: 0.35, bounce: 0.3))
        ], set: move)
        while !Task.isCancelled {
            await playMotion([
                MotionStep(Pose(tilt: 7, isWinking: true), 0.5, .spring(duration: 0.3, bounce: 0.3)),
                MotionStep(Pose(), 2.9, .spring(duration: 0.35, bounce: 0.25))
            ], set: move)
        }
    }
}

// Moves and shrinks Atlas with one number, so the two always go together.
private struct AtlasFlight: GeometryEffect {
    var progress: Double
    let from: CGSize
    let to: CGSize
    let endScale: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let scale = 1 + (endScale - 1) * progress
        // The scale is around the middle of Atlas.
        let x = size.width / 2 * (1 - scale) + from.width + (to.width - from.width) * progress
        let y = size.height / 2 * (1 - scale) + from.height + (to.height - from.height) * progress
        return ProjectionTransform(CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: x, ty: y))
    }
}

#Preview("Loading") {
    SplashView(isReady: false, atlasPlace: { nil }, onLanded: {}, onFinish: { _ in })
}
