//
//  HeaderBlock.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// The coloured block at the top of a page, with round corners at the bottom.
// It's drawn behind the header and reaches the edges of the screen and the top.
struct HeaderBlock: ViewModifier {
    let fill: Color
    let edge: Color
    let glow: Color
    // More than any screen, so there's no gap when the page is pulled down.
    private let above: CGFloat = 1000

    func body(content: Content) -> some View {
        content
            .padding(.bottom, MASpacing.lg)
            .background {
                GeometryReader { geo in
                    // Outside a scroll view it only adds the page padding.
                    let page = geo.bounds(of: .scrollView)?.width ?? geo.size.width + MASpacing.page * 2
                    let left = geo.bounds(of: .scrollView) == nil ? MASpacing.page : geo.frame(in: .scrollView).minX
                    block(height: geo.size.height + above)
                        .frame(width: page, height: geo.size.height + above)
                        .offset(x: -left, y: -above)
                }
                .accessibilityHidden(true)
            }
    }

    private func block(height: CGFloat) -> some View {
        let shape = UnevenRoundedRectangle(bottomLeadingRadius: 30, bottomTrailingRadius: 30, style: .continuous)
        return shape.fill(fill)
            .overlay(alignment: .topTrailing) {
                Circle().fill(glow)
                    .frame(width: 230, height: 230)
                    .offset(x: 80, y: above - 170)
            }
            .clipShape(shape)
            .background(shape.fill(edge).offset(y: MASize.edge))
    }
}

extension View {
    func headerBlock() -> some View {
        modifier(HeaderBlock(fill: Color.ma.bgSurface, edge: Color.ma.edge, glow: Color.ma.headerGlow))
    }

    // The coloured header with the player's level.
    func levelHeaderBlock() -> some View {
        modifier(HeaderBlock(fill: Color.ma.levelHeader, edge: .clear, glow: Color.ma.textOnHeader.opacity(0.1)))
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
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 80 } action: { _, scrolled in
                isScrolled = scrolled
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(darkHeader && !isScrolled ? .dark : nil, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.headline.weight(.bold))
                        .fontDesign(.rounded)
                        .foregroundStyle(Color.ma.textPrimary)
                        .opacity(isScrolled || always ? 1 : 0)
                }
            }
    }
}
