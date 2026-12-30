//
//  HeaderBlock.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

extension EnvironmentValues {
    // True on a page that was opened from a card on Play home.
    @Entry var opensFromCard = false
    // True for a moment before that page goes back into its card.
    @Entry var isGoingBackToCard = false
}

// How high the header is and its colour, so the bar at the top can match it.
struct HeaderInfo: Equatable {
    var height: CGFloat
    var fill: Color
}

private struct HeaderInfoKey: PreferenceKey {
    static let defaultValue: HeaderInfo? = nil

    static func reduce(value: inout HeaderInfo?, nextValue: () -> HeaderInfo?) {
        value = value ?? nextValue()
    }
}

// Where the character is, so the circle is always right behind it.
private struct HeaderCharacterKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil

    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

// The coloured block at the top of a page, with round corners at the bottom.
// It's drawn behind the header and reaches the edges of the screen and the top.
struct HeaderBlock: ViewModifier {
    let fill: Color
    let edge: Color
    let glow: Color
    var bottomPadding: CGFloat = MASpacing.lg
    // More than any screen, so there's no gap when the page is pulled down.
    private let above: CGFloat = 1000
    // How far the circle comes out around the character. More would be cut off by the edge of the screen.
    private let circleMargin: CGFloat = 10

    @Environment(\.opensFromCard) private var opensFromCard
    @Environment(\.isGoingBackToCard) private var isGoingBack
    @ReducedMotion private var reduceMotion
    // The card's colour fills the header first and then shrinks to the circle.
    // Going back it's the other way round.
    @State private var hasShrunk = false

    func body(content: Content) -> some View {
        content
            .padding(.bottom, bottomPadding)
            .background {
                GeometryReader { geo in
                    Color.clear.preference(key: HeaderInfoKey.self, value: HeaderInfo(height: geo.size.height, fill: fill))
                }
            }
            // The circle is behind the character, or in the corner when there is none.
            .backgroundPreferenceValue(HeaderCharacterKey.self) { anchor in
                GeometryReader { geo in
                    // Outside a scroll view it only adds the page padding.
                    let page = geo.bounds(of: .scrollView)?.width ?? geo.size.width + MASpacing.page * 2
                    let left = geo.bounds(of: .scrollView) == nil ? MASpacing.page : geo.frame(in: .scrollView).minX
                    let character = anchor.map { geo[$0] }
                    let center = character.map { CGPoint(x: left + $0.midX, y: above + $0.midY) }
                        ?? CGPoint(x: page - 38, y: above - 56)
                    block(circle: center, size: character.map { $0.height + circleMargin * 2 } ?? 230,
                          isFilled: character != nil && isFilled)
                        .frame(width: page, height: geo.size.height + above)
                        .offset(x: -left, y: -above)
                }
                .accessibilityHidden(true)
            }
            .onAppear {
                withAnimation(.spring(duration: 0.5, bounce: 0.1).delay(0.15)) { hasShrunk = true }
            }
    }

    private var isFilled: Bool { opensFromCard && (!hasShrunk || isGoingBack) && !reduceMotion }

    private func block(circle center: CGPoint, size: CGFloat, isFilled: Bool) -> some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous)
        return shape.fill(fill)
            .overlay {
                Circle().fill(glow)
                    .frame(width: size, height: size)
                    .scaleEffect(isFilled ? 12 : 1)
                    .position(center)
            }
            .clipShape(shape)
            .background(shape.fill(edge).offset(y: MASize.edge))
    }
}

extension View {
    func headerBlock(character: CharacterKind? = nil, bottomPadding: CGFloat = MASpacing.lg) -> some View {
        modifier(HeaderBlock(fill: Color.ma.bgSurface, edge: Color.ma.edge,
                             glow: character?.color ?? Color.ma.headerGlow, bottomPadding: bottomPadding))
    }

    // The coloured header with the player's level.
    func levelHeaderBlock() -> some View {
        modifier(HeaderBlock(fill: Color.ma.levelHeader, edge: .clear, glow: Color.ma.textOnHeader.opacity(0.1)))
    }

    // Put this on the character in a header, so the circle is drawn behind it.
    func headerCharacter() -> some View {
        anchorPreference(key: HeaderCharacterKey.self, value: .bounds) { $0 }
    }

    // The page's name. The bar only shows it after the big title has scrolled away,
    // so it isn't there twice.
    // Forms have no big title, so they always show it.
    func screenTitle(_ title: String, always: Bool = false, darkHeader: Bool = false) -> some View {
        modifier(ScreenTitle(title: title, always: always, darkHeader: darkHeader))
    }
}

private struct ScreenTitle: ViewModifier {
    let title: String
    let always: Bool
    // The level header is dark in light mode too, so the clock has to be white on it.
    let darkHeader: Bool
    @Environment(\.tabBarSpace) private var tabBarSpace
    @State private var header: HeaderInfo?
    @State private var scrolled: CGFloat = 0

    private var isScrolled: Bool { scrolled > 80 }
    // True when the header has left the screen.
    private var isPastHeader: Bool { scrolled > (header?.height ?? 0) }

    func body(content: Content) -> some View {
        content
            // In steps of 10, so the page isn't updated for every point.
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                ((geo.contentOffset.y + geo.contentInsets.top) / 10).rounded(.down) * 10
            } action: { _, new in
                scrolled = min(max(new, 0), 2000)
            }
            .onPreferenceChange(HeaderInfoKey.self) { header = $0 }
            // iOS blurs the page behind the bar in its own grey. This keeps the colour of the page.
            .scrollEdgeEffectHidden(true, for: .top)
            .overlay(alignment: .top) {
                if scrolled > 0 {
                    Color.clear.frame(height: 0)
                        .background(isPastHeader ? Color.ma.bgBase : (header?.fill ?? Color.ma.bgBase), ignoresSafeAreaEdges: .top)
                        .accessibilityHidden(true)
                }
            }
            // The last button of a page always ends above the tab bar.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if tabBarSpace > 0 { Color.clear.frame(height: tabBarSpace) }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .toolbarColorScheme(darkHeader && !isPastHeader ? .dark : nil, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .fontDesign(.rounded)
                        .foregroundStyle(darkHeader && !isPastHeader ? Color.ma.textOnHeader : Color.ma.textPrimary)
                        .opacity(isScrolled || always ? 1 : 0)
                }
            }
    }
}
