//
//  SoundPlayer.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 24/12/2026.
//

import AVFoundation

// Short sounds for answers and results. The notes are made in code,
// so there are no audio files in the app.
enum SoundEffect: CaseIterable {
    case correct, wrong, timeUp, finished

    // Each note is a pitch in Hz and how long it lasts in seconds.
    var notes: [(pitch: Double, length: Double)] {
        switch self {
        case .correct: [(660, 0.09), (880, 0.16)]
        case .wrong: [(260, 0.12), (196, 0.2)]
        case .timeUp: [(440, 0.1), (440, 0.18)]
        case .finished: [(523, 0.1), (659, 0.1), (784, 0.1), (1047, 0.25)]
        }
    }
}

@MainActor
final class SoundPlayer {
    static let shared = SoundPlayer()

    private var players: [SoundEffect: AVAudioPlayer] = [:]

    // Does nothing when sound effects are off in the settings.
    func play(_ effect: SoundEffect) {
        guard UserDefaults.standard.object(forKey: AppPreferences.soundOn) as? Bool ?? true else { return }
        if players.isEmpty {
            // Ambient follows the silent switch and doesn't stop the user's music.
            try? AVAudioSession.sharedInstance().setCategory(.ambient)
        }
        let player = players[effect] ?? (try? AVAudioPlayer(data: Self.wav(for: effect.notes)))
        players[effect] = player
        player?.currentTime = 0
        player?.play()
    }

    // Builds a mono 16-bit wav file from the notes.
    static func wav(for notes: [(pitch: Double, length: Double)]) -> Data {
        let rate = 44_100.0
        var samples: [Int16] = []
        for note in notes {
            let count = Int(note.length * rate)
            for i in 0..<count {
                let time = Double(i) / rate
                // Fades in and out so the note doesn't click.
                let fade = min(1, time / 0.01, (note.length - time) / 0.04)
                samples.append(Int16(sin(2 * .pi * note.pitch * time) * fade * 0.3 * Double(Int16.max)))
            }
        }

        var data = Data()
        func add<T: FixedWidthInteger>(_ value: T) {
            withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) }
        }
        let size = UInt32(samples.count * 2)
        data.append(contentsOf: "RIFF".utf8)
        add(36 + size)
        data.append(contentsOf: "WAVEfmt ".utf8)
        add(UInt32(16))          // size of this part
        add(UInt16(1))           // plain PCM
        add(UInt16(1))           // one channel
        add(UInt32(rate))
        add(UInt32(rate) * 2)    // bytes per second
        add(UInt16(2))           // bytes per sample
        add(UInt16(16))          // bits per sample
        data.append(contentsOf: "data".utf8)
        add(size)
        samples.forEach { add($0) }
        return data
    }
}
