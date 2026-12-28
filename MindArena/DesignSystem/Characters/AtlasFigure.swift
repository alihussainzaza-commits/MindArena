//
//  AtlasFigure.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// What Atlas's face shows.
enum AtlasFace: Equatable {
    case neutral, happy, laughing, thinking, kind, defeated, surprised, asleep, dizzy, silly, wink
}

// Where every part of Atlas is at one moment. Animations only change these numbers.
struct AtlasPose: Equatable {
    var face = AtlasFace.neutral
    // Where he looks, from -1 to 1.
    var look = CGSize.zero
    var eyesClosed = false

    // Degrees. 0 is hanging down, 180 is straight up.
    var leftArm = 12.0
    var rightArm = 12.0

    var antenna = 0.0
    // How far the antenna has jumped off his head.
    var antennaLift = 0.0

    var headTilt = 0.0
    var headDrop = 0.0

    // The whole robot.
    var x = 0.0
    var y = 0.0
    var turn = 0.0
    var flip = 0.0
    var scale = 1.0
    var squash = 1.0

    var prop = AtlasProp.none
}

// Things he can hold or that float around him.
enum AtlasProp: Equatable {
    case none, sleep, juggle, magnifier, stars, confetti, cable, cablePluggedIn
}

// Atlas, drawn with shapes. Every part is separate so it can move by itself.
// He is drawn 200 wide and 230 high and then scaled to the size.
struct AtlasFigure: View {
    var pose = AtlasPose()
    var size: CGFloat = 64
    var antennaBlinks = false
    // Cream on a pink card, so he can be seen.
    var shell = Color.ma.atlasPink

    private var unit: CGFloat { size / 230 }

    var body: some View {
        ZStack {
            arm(angle: pose.leftArm, isLeft: true)
            arm(angle: pose.rightArm, isLeft: false)
            torso
            VStack(spacing: -4) {
                antenna
                head
            }
            .rotationEffect(.degrees(pose.headTilt), anchor: .bottom)
            .offset(y: -42 + pose.headDrop)
            AtlasPropView(prop: pose.prop)
        }
        .frame(width: 200, height: 230)
        .scaleEffect(x: 2 - pose.squash, y: pose.squash, anchor: .bottom)
        .rotationEffect(.degrees(pose.turn))
        .rotation3DEffect(.degrees(pose.flip), axis: (1, 0, 0), perspective: 0.4)
        .scaleEffect(pose.scale)
        .offset(x: pose.x, y: pose.y)
        .scaleEffect(unit)
        .frame(width: size * 200 / 230, height: size)
    }

    private var torso: some View {
        UnevenRoundedRectangle(topLeadingRadius: 30, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: 30, style: .continuous)
            .fill(Color.ma.atlasBody)
            .frame(width: 86, height: 72)
            .overlay { Circle().fill(Color.ma.accent).frame(width: 22, height: 22).offset(y: -4) }
            .offset(y: 72)
    }

    private func arm(angle: Double, isLeft: Bool) -> some View {
        Capsule()
            .fill(shell)
            .frame(width: 20, height: 62)
            .rotationEffect(.degrees(isLeft ? angle : -angle), anchor: UnitPoint(x: 0.5, y: 0.15))
            .offset(x: isLeft ? -46 : 46, y: 72)
    }

    private var antenna: some View {
        VStack(spacing: -2) {
            AntennaLight(blinks: antennaBlinks)
            Capsule().fill(shell).frame(width: 7, height: 24)
        }
        .rotationEffect(.degrees(pose.antenna), anchor: .bottom)
        .offset(y: -pose.antennaLift)
    }

    private var head: some View {
        RoundedRectangle(cornerRadius: 44, style: .continuous)
            .fill(shell)
            .frame(width: 144, height: 112)
            .overlay {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Color.ma.textOnPrimary)
                    .frame(width: 112, height: 78)
                    .overlay { AtlasFaceView(face: pose.face, look: pose.look, eyesClosed: pose.eyesClosed) }
            }
    }
}

// The light on the antenna. It blinks while something is loading.
private struct AntennaLight: View {
    let blinks: Bool

    var body: some View {
        if blinks {
            TimelineView(.periodic(from: .now, by: 0.4)) { time in
                let isOn = Int(time.date.timeIntervalSinceReferenceDate / 0.4).isMultiple(of: 2)
                ball.opacity(isOn ? 1 : 0.25)
            }
        } else {
            ball
        }
    }

    private var ball: some View { Circle().fill(Color.ma.accent).frame(width: 24, height: 24) }
}

// Eyes and mouth in lime on the dark screen.
struct AtlasFaceView: View {
    let face: AtlasFace
    var look = CGSize.zero
    var eyesClosed = false

    private let line = StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)

    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 32) {
                eye(isLeft: true)
                eye(isLeft: false)
            }
            .scaleEffect(y: eyesClosed ? 0.12 : 1)
            mouth
        }
        .offset(x: look.width * 11, y: look.height * 8)
        .foregroundStyle(Color.ma.accent)
    }

    @ViewBuilder
    private func eye(isLeft: Bool) -> some View {
        Group {
            switch face {
            case .neutral, .kind: Circle().frame(width: 17, height: 17)
            case .thinking: Circle().frame(width: 15, height: 15).offset(x: 5, y: -4)
            case .happy, .laughing: SmileShape(bend: -1).stroke(style: line).frame(width: 20, height: 11)
            case .asleep: SmileShape(bend: 0.6).stroke(style: line).frame(width: 20, height: 9)
            case .surprised: Circle().stroke(lineWidth: 6).frame(width: 20, height: 20)
            case .dizzy: Image(systemName: "xmark").font(.system(size: 21, weight: .black))
            case .defeated: SmileShape(bend: isLeft ? 0 : 0).stroke(style: line).frame(width: 18, height: 8)
                    .rotationEffect(.degrees(isLeft ? -18 : 18))
            case .silly: Circle().frame(width: isLeft ? 24 : 12, height: isLeft ? 24 : 12)
            case .wink:
                if isLeft {
                    Circle().frame(width: 17, height: 17)
                } else {
                    SmileShape(bend: -1).stroke(style: line).frame(width: 20, height: 10)
                }
            }
        }
        .frame(width: 24, height: 24)
    }

    @ViewBuilder
    private var mouth: some View {
        Group {
            switch face {
            case .neutral, .thinking: Capsule().frame(width: 22, height: 7)
            case .happy, .wink: SmileShape(bend: 1).stroke(style: line).frame(width: 28, height: 11)
            case .kind: SmileShape(bend: 1).stroke(style: line).frame(width: 24, height: 7)
            case .laughing:
                UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20).frame(width: 34, height: 18)
            case .defeated: SmileShape(bend: -1).stroke(style: line).frame(width: 24, height: 9)
            case .surprised, .asleep: Circle().frame(width: 13, height: 13)
            case .dizzy: SmileShape(bend: -0.6).stroke(style: line).frame(width: 30, height: 9)
            case .silly:
                Capsule().frame(width: 34, height: 7)
                    .overlay(alignment: .bottomTrailing) {
                        UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9)
                            .fill(Color.ma.atlasPink).frame(width: 15, height: 14).offset(x: -3, y: 11)
                    }
            }
        }
        .frame(height: 18)
    }
}

// Atlas in the app. The mood picks his face, VoiceOver only hears one short label.
struct AtlasView: View {
    var mood: BotMood = .neutral
    var size: CGFloat = 64

    var body: some View {
        AtlasFigure(pose: AtlasPose(face: mood.face), size: size)
            .motion(.spring(duration: 0.3), value: mood)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(mood.label)
    }
}

extension BotMood {
    var face: AtlasFace {
        switch self {
        case .neutral: .neutral
        case .thinking: .thinking
        case .happy: .happy
        case .defeated: .defeated
        }
    }
}

#Preview("Faces · dark") {
    let faces: [AtlasFace] = [.neutral, .happy, .laughing, .thinking, .kind, .defeated, .surprised, .asleep, .dizzy, .silly, .wink]
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))]) {
            ForEach(faces.indices, id: \.self) { AtlasFigure(pose: AtlasPose(face: faces[$0], leftArm: 12, rightArm: $0 == 1 ? 150 : 12), size: 110) }
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))], spacing: 30) {
            AtlasFigure(pose: AtlasPose(face: .asleep, prop: .sleep), size: 110)
            AtlasFigure(pose: AtlasPose(face: .happy, leftArm: 120, rightArm: 120, prop: .juggle), size: 110)
            AtlasFigure(pose: AtlasPose(rightArm: 130, prop: .magnifier), size: 110)
            AtlasFigure(pose: AtlasPose(face: .dizzy, prop: .stars), size: 110)
            AtlasFigure(pose: AtlasPose(face: .surprised, leftArm: 80, rightArm: 80, prop: .cable), size: 110)
            AtlasFigure(pose: AtlasPose(face: .happy, leftArm: 80, rightArm: 80, prop: .cablePluggedIn), size: 110)
        }
        .padding(.vertical, 40)
    }
    .maScreenBackground()
    .preferredColorScheme(.dark)
}
