//
//  ConnectionBanner.swift
//  MindArena
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import SwiftUI

// A small strip at the top of a live room that says when another player drops or comes back.
// It always takes the same height, so nothing under the player's finger moves, and taps go through.
struct ConnectionBanner: View {
    let notice: ConnectionNotices.Notice?
    @ReducedMotion private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    // Very large text gets two lines, so long names still fit.
    private var lines: Int { typeSize.isAccessibilitySize ? 2 : 1 }

    var body: some View {
        ZStack {
            // Keeps the height the same with or without a message.
            row(text: " ", icon: "wifi", tint: .clear)
                .hidden()
            if let notice {
                row(text: notice.text, icon: icon(for: notice), tint: tint(for: notice))
                    .id(notice.text)
                    .transition(reduceMotion ? .identity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: notice)
        .padding(.horizontal, MASpacing.page)
        .padding(.bottom, MASpacing.xs)
        .frame(maxWidth: MASpacing.readableWidth)
        .frame(maxWidth: .infinity)
        .clipped()
        .allowsHitTesting(false)
        .onChange(of: notice) { _, new in
            guard let new else { return }
            AccessibilityNotification.Announcement(new.text).post()
        }
    }

    private func row(text: String, icon: String, tint: Color) -> some View {
        HStack(spacing: MASpacing.sm) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(text)
                .font(MAFont.caption.weight(.semibold))
                .foregroundStyle(Color.ma.textPrimary)
                .lineLimit(lines, reservesSpace: true)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, MASpacing.md)
        .padding(.vertical, MASpacing.sm)
        .background(Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func icon(for notice: ConnectionNotices.Notice) -> String {
        switch notice.kind {
        case .lost: "wifi.slash"
        case .back: "wifi"
        case .left: "person.crop.circle.badge.xmark"
        }
    }

    private func tint(for notice: ConnectionNotices.Notice) -> Color {
        switch notice.kind {
        case .lost: Color.ma.textWarning
        case .back: Color.ma.textCorrect
        case .left: Color.ma.textMuted
        }
    }
}

#Preview("Connection banner · dark") {
    VStack(spacing: MASpacing.md) {
        ConnectionBanner(notice: .init(kind: .lost, text: "Sara and Omar lost connection"))
        ConnectionBanner(notice: .init(kind: .back, text: "Sara is back online"))
        ConnectionBanner(notice: .init(kind: .left, text: "Omar left the game"))
        ConnectionBanner(notice: nil)
    }
    .maScreenBackground()
    .preferredColorScheme(.dark)
}
