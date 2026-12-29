//
//  SplashView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// The loading screen. Its first frame is the same picture as the launch image, so it
// looks like iOS never stopped: then Atlas hops, the name pops up and the dots bounce.
struct SplashView: View {
    // True when the app knows which screen comes next.
    let isReady: Bool
    let onFinish: () -> Void

    // How Atlas looks at one moment.
    private struct Pose {
        var y = 0.0
        var squash = 1.0
        var tilt = 0.0
        var isWinking = false
    }

    // Long enough to see the hop and the name.
    static let shortest = 1.8

    @ReducedMotion private var reduceMotion
    @State private var pose = Pose()
    @State private var start = Date.now
    @State private var showsName = false
    @State private var isLongEnough = false

    var body: some View {
        ZStack {
            Color.ma.cream
            Circle().fill(Color.ma.splashGlow).frame(width: 300, height: 300)
            AtlasHead(pose: AtlasPose(face: pose.isWinking ? .wink : .bright))
                .rotationEffect(.degrees(pose.tilt), anchor: UnitPoint(x: 0.5, y: 0.92))
                .scaleEffect(x: 2 - pose.squash, y: pose.squash, anchor: UnitPoint(x: 0.5, y: 0.92))
                .offset(y: -6 + pose.y)
            name.offset(y: 201)
            if !reduceMotion { dots.offset(y: 257) }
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
        .task { await play() }
        .task {
            if !reduceMotion { try? await Task.sleep(for: .seconds(Self.shortest)) }
            isLongEnough = true
        }
        .onChange(of: isReady && isLongEnough, initial: true) { _, isDone in
            if isDone { onFinish() }
        }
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

    // The hop, and then a wink now and again while it's still loading.
    private func play() async {
        guard !reduceMotion else { return }
        try? await Task.sleep(for: .seconds(0.3))
        await playMotion([
            MotionStep(Pose(squash: 0.85), 0.2, .easeOut(duration: 0.18)),
            MotionStep(Pose(y: -58, squash: 1.06), 0.32, .easeOut(duration: 0.32)),
            MotionStep(Pose(squash: 1.03), 0.18, .easeIn(duration: 0.18)),
            MotionStep(Pose(squash: 0.84), 0.13, .easeOut(duration: 0.12)),
            MotionStep(Pose(y: -11, squash: 1.04), 0.2, .easeOut(duration: 0.2)),
            MotionStep(Pose(), 0.77, .spring(duration: 0.35, bounce: 0.3))
        ]) { pose = $0 }
        while !Task.isCancelled {
            await playMotion([
                MotionStep(Pose(tilt: 7, isWinking: true), 0.5, .spring(duration: 0.3, bounce: 0.3)),
                MotionStep(Pose(), 2.9, .spring(duration: 0.35, bounce: 0.25))
            ]) { pose = $0 }
        }
    }
}

#Preview("Loading") {
    SplashView(isReady: false) {}
}
