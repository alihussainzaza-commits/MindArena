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
    // Big open eyes, like in the logo.
    case bright
}

// Orange everywhere, cream on the coloured cards so he can be seen.
enum AtlasStyle {
    case orange, cream

    var head: Color { self == .orange ? Color.ma.atlasHead : Color.ma.cream }
    var headEdge: Color { self == .orange ? Color.ma.atlasEdge : Color.ma.creamEdge }
}

extension EnvironmentValues {
    // The level header is dark in light mode too, so the antenna needs its light colour there.
    @Entry var isOnDarkHeader = false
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
    var style = AtlasStyle.orange
    // 0 is only his head, like on the loading screen. 1 is all of him.
    var bodyGrowth = 1.0

    private var unit: CGFloat { size / 230 }

    var body: some View {
        ZStack {
            ZStack {
                arm(angle: pose.leftArm, isLeft: true)
                arm(angle: pose.rightArm, isLeft: false)
                torso
            }
            .frame(width: 200, height: 230)
            // Comes out from under the head.
            .scaleEffect(bodyGrowth, anchor: UnitPoint(x: 0.5, y: 0.5))
            .opacity(bodyGrowth == 0 ? 0 : 1)
            AtlasHead(pose: pose, style: style, antennaBlinks: antennaBlinks)
                .rotationEffect(.degrees(pose.headTilt), anchor: UnitPoint(x: 0.5, y: 0.92))
                .scaleEffect(0.95)
                .offset(y: -43 + pose.headDrop)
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
            .fill(Color.ma.atlasEdge)
            .frame(width: 86, height: 72)
            .overlay { Circle().fill(Color.ma.accent).frame(width: 22, height: 22).offset(y: -4) }
            .offset(y: 72)
    }

    // The hand is at the end of the arm.
    private func arm(angle: Double, isLeft: Bool) -> some View {
        Capsule()
            .fill(Color.ma.atlasEdge)
            .frame(width: 20, height: 62)
            .overlay(alignment: .bottom) { Circle().fill(Color.ma.atlasHead).frame(width: 26, height: 26).offset(y: 4) }
            .rotationEffect(.degrees(isLeft ? angle : -angle), anchor: UnitPoint(x: 0.5, y: 0.15))
            .offset(x: isLeft ? -46 : 46, y: 72)
    }
}

// His head with the ears and the antenna, with the same numbers as the logo (200 x 200).
// The loading screen only shows the head. The ears are part of it, so they always move along.
struct AtlasHead: View {
    var pose = AtlasPose(face: .bright)
    var style = AtlasStyle.orange
    var antennaBlinks = false
    @Environment(\.isOnDarkHeader) private var isOnDarkHeader

    private var stick: Color {
        if style == .cream { return Color.ma.cream }
        return isOnDarkHeader ? Color.ma.atlasStickOnDark : Color.ma.atlasStick
    }

    var body: some View {
        ZStack {
            antenna
            ear.position(x: 27, y: 117)
            ear.position(x: 173, y: 117)
            RoundedRectangle(cornerRadius: 50).fill(style.headEdge)
                .frame(width: 148, height: 122).position(x: 100, y: 123)
            RoundedRectangle(cornerRadius: 50).fill(style.head)
                .frame(width: 148, height: 120).position(x: 100, y: 116)
            RoundedRectangle(cornerRadius: 36).fill(Color.ma.textOnPrimary)
                .frame(width: 116, height: 86)
                .overlay { AtlasFaceView(face: pose.face, look: pose.look, eyesClosed: pose.eyesClosed) }
                .position(x: 100, y: 116)
        }
        .frame(width: 200, height: 200)
    }

    private var ear: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 14).fill(Color.ma.atlasEarEdge).frame(width: 30, height: 46).offset(y: 4)
            RoundedRectangle(cornerRadius: 14).fill(Color.ma.atlasEar).frame(width: 30, height: 45)
        }
        .frame(width: 30, height: 50, alignment: .top)
    }

    private var antenna: some View {
        ZStack(alignment: .top) {
            Rectangle().fill(stick).frame(width: 9, height: 36).offset(y: 19)
            AntennaLight(blinks: antennaBlinks)
        }
        .frame(width: 26, height: 55, alignment: .top)
        .rotationEffect(.degrees(pose.antenna), anchor: .bottom)
        .position(x: 100, y: 44.5)
        .offset(y: -pose.antennaLift)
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

    private var ball: some View { Circle().fill(Color.ma.accent).frame(width: 26, height: 26) }
}

// Eyes and mouth in lime on the dark screen.
struct AtlasFaceView: View {
    let face: AtlasFace
    var look = CGSize.zero
    var eyesClosed = false

    private let line = StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)

    var body: some View {
        Group {
            if face == .bright || face == .wink {
                logoFace
            } else {
                VStack(spacing: 9) {
                    HStack(spacing: 32) {
                        eye(isLeft: true)
                        eye(isLeft: false)
                    }
                    .scaleEffect(y: eyesClosed ? 0.12 : 1)
                    mouth
                }
            }
        }
        .offset(x: look.width * 11, y: look.height * 8)
        .foregroundStyle(Color.ma.accent)
    }

    // The face of the logo: big eyes and an open smile. Only the right eye changes for a wink.
    private var logoFace: some View {
        ZStack {
            Ellipse().frame(width: 22, height: 28)
                .scaleEffect(y: eyesClosed ? 0.12 : 1)
                .position(x: 35, y: 33)
            Group {
                if face == .wink {
                    WinkShape().stroke(style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                        .frame(width: 24, height: 13)
                } else {
                    Ellipse().frame(width: 22, height: 28).scaleEffect(y: eyesClosed ? 0.12 : 1)
                }
            }
            .position(x: 81, y: 33)
            OpenSmile().frame(width: 30, height: 21).position(x: 58, y: 62.5)
        }
        .frame(width: 116, height: 86)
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
            // Drawn in logoFace.
            case .bright, .wink: EmptyView()
            }
        }
        .frame(width: 24, height: 24)
    }

    @ViewBuilder
    private var mouth: some View {
        Group {
            switch face {
            case .neutral, .thinking: Capsule().frame(width: 22, height: 7)
            case .happy: SmileShape(bend: 1).stroke(style: line).frame(width: 28, height: 11)
            case .kind: SmileShape(bend: 1).stroke(style: line).frame(width: 24, height: 7)
            case .laughing:
                UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20).frame(width: 34, height: 18)
            case .defeated: SmileShape(bend: -1).stroke(style: line).frame(width: 24, height: 9)
            case .surprised, .asleep: Circle().frame(width: 13, height: 13)
            case .bright, .wink: EmptyView()
            case .dizzy: SmileShape(bend: -0.6).stroke(style: line).frame(width: 30, height: 9)
            case .silly:
                Capsule().frame(width: 34, height: 7)
                    .overlay(alignment: .bottomTrailing) {
                        UnevenRoundedRectangle(bottomLeadingRadius: 9, bottomTrailingRadius: 9)
                            .fill(Color.ma.creativity).frame(width: 15, height: 14).offset(x: -3, y: 11)
                    }
            }
        }
        .frame(height: 18)
    }
}

// The closed eye and the mouth, with the curves of the logo.
private struct WinkShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - 3.25))
        path.addCurve(to: CGPoint(x: rect.maxX, y: rect.maxY - 3.25),
                      control1: CGPoint(x: rect.minX + 4, y: rect.minY - 3.25), control2: CGPoint(x: rect.minX + 20, y: rect.minY - 3.25))
        return path
    }
}

private struct OpenSmile: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addCurve(to: CGPoint(x: rect.minX, y: rect.minY),
                      control1: CGPoint(x: rect.maxX, y: rect.maxY), control2: CGPoint(x: rect.minX, y: rect.maxY))
        return path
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
    let faces: [AtlasFace] = [.neutral, .happy, .laughing, .thinking, .kind, .defeated, .surprised, .asleep, .dizzy, .silly, .wink, .bright]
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
