//
//  QuestionMediaView.swift
//  MindArena
//
//  Created by Hamza Rasheed on 15/12/2026.
//

import SwiftUI
import AVKit

// Shows a question's image, audio or video from Cloudinary with its text
// alternative, so the admin can check the media before approving.
struct QuestionMediaView: View {
    let media: QuestionMedia
    // Players just see the media. The admin also sees the type and the text alternative.
    var showsDetails = true
    @State private var player: AVPlayer?

    private var url: URL? { URL(string: media.url) }

    var body: some View {
        VStack(alignment: .leading, spacing: MASpacing.sm) {
            if showsDetails {
                Label("\(media.kind.title) attached", systemImage: media.kind.icon)
                    .font(MAFont.contextLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.ma.textMuted)
            }

            if let url {
                content(url)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
            } else {
                Label("The file hasn't finished uploading.", systemImage: "exclamationmark.triangle")
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textWarning)
            }

            if showsDetails {
                Text(media.altText.isEmpty ? "Text alternative: missing" : "Text alternative: \(media.altText)")
                    .font(MAFont.caption)
                    .foregroundStyle(media.altText.isEmpty ? Color.ma.textWarning : Color.ma.textMuted)
            } else if media.kind == .audio && !media.altText.isEmpty {
                // Audio has nothing to look at, so players get the transcript.
                Text(media.altText)
                    .font(MAFont.caption)
                    .foregroundStyle(Color.ma.textMuted)
            }
        }
        .onDisappear { player?.pause() }
    }

    @ViewBuilder
    private func content(_ url: URL) -> some View {
        switch media.kind {
        case .image:
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                case .failure:
                    Label("The image couldn't load.", systemImage: "photo")
                        .font(MAFont.caption)
                        .foregroundStyle(Color.ma.textWarning)
                default:
                    ProgressView().frame(height: 160)
                }
            }
            .frame(maxHeight: 260)
            .accessibilityLabel(media.altText)
        case .audio, .video:
            // The same player works for both, audio just shows the controls.
            VideoPlayer(player: player)
                .frame(height: media.kind == .video ? 220 : 60)
                .onAppear { if player == nil { player = AVPlayer(url: url) } }
                .accessibilityLabel("\(media.kind.title): \(media.altText)")
        }
    }
}

#Preview("Image · dark") {
    QuestionMediaView(media: QuestionMedia(kind: .image, altText: "A bar chart of rainfall by month",
                                           url: "https://res.cloudinary.com/demo/image/upload/sample.jpg"))
        .padding(MASpacing.page)
        .maScreenBackground()
        .preferredColorScheme(.dark)
}

#Preview("Not uploaded · light") {
    QuestionMediaView(media: QuestionMedia(kind: .audio, altText: "", url: ""))
        .padding(MASpacing.page)
        .maScreenBackground()
        .preferredColorScheme(.light)
}
