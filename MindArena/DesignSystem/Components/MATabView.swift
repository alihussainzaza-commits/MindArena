//
//  MATabView.swift
//  MindArena
//
//  Created by Yousif Husain Kadhem on 28/12/2026.
//

import SwiftUI

// One tab: its name, icon and page.
struct MATab: Identifiable {
    let title: String
    let icon: String
    // Empties the router of a tab that has one, so it starts at its first page.
    var goToStart: (() -> Void)?
    let page: () -> AnyView

    var id: String { title }

    init(_ title: String, icon: String, goToStart: (() -> Void)? = nil, @ViewBuilder page: @escaping () -> some View) {
        self.title = title
        self.icon = icon
        self.goToStart = goToStart
        self.page = { AnyView(page()) }
    }
}

extension EnvironmentValues {
    // How much of the bottom our own tab bar covers. 0 when there is none.
    @Entry var tabBarSpace: CGFloat = 0
}

// Pages that need the whole screen, like a live game, hide the tab bar.
@MainActor
@Observable
final class TabBarState {
    var hiddenBy = 0
}

// Our own bar on iPhone. iPad keeps Apple's bar, because it can turn into a sidebar.
struct MATabView: View {
    let tabs: [MATab]
    @State private var selection: String
    @State private var starts: [String: Int] = [:]
    @State private var bar = TabBarState()
    @Environment(\.horizontalSizeClass) private var sizeClass

    init(_ tabs: [MATab]) {
        self.tabs = tabs
        _selection = State(initialValue: tabs.first?.id ?? "")
    }

    private var usesOwnBar: Bool { sizeClass == .compact }
    private var showsOwnBar: Bool { usesOwnBar && bar.hiddenBy == 0 }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(tabs) { tab in
                Tab(tab.title, systemImage: tab.icon, value: tab.id) {
                    tab.page()
                        .id(starts[tab.id] ?? 0)
                        .toolbar(usesOwnBar ? .hidden : .automatic, for: .tabBar)
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(Color.ma.textAccent)
        .overlay(alignment: .bottom) {
            if showsOwnBar {
                MATabBar(tabs: tabs, selection: selection, onTap: open)
            }
        }
        // The keyboard covers the bar instead of pushing it up.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .environment(bar)
        // A tab always opens at its first page, so the one we left is reset.
        .onChange(of: selection) { old, _ in
            if let tab = tabs.first(where: { $0.id == old }) { reset(tab) }
        }
        // Every page leaves this much room at the end, see ScreenTitle. Space added here
        // around the NavigationStack doesn't reach the pages inside it.
        .environment(\.tabBarSpace, showsOwnBar ? MATabBar.height : 0)
    }

    private func open(_ tab: MATab) {
        if tab.id == selection {
            reset(tab)
        } else {
            selection = tab.id
        }
    }

    // A new id makes the page again from the start.
    private func reset(_ tab: MATab) {
        tab.goToStart?()
        starts[tab.id, default: 0] += 1
    }
}

// A floating bar with an orange pill on the open tab.
struct MATabBar: View {
    static let height: CGFloat = 80
    let tabs: [MATab]
    let selection: String
    let onTap: (MATab) -> Void
    @Namespace private var pill
    @ReducedMotion private var reduceMotion
    @State private var bounces = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let isSelected = tab.id == selection
                Button {
                    onTap(tab)
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.icon)
                            .symbolVariant(.fill)
                            .font(.system(size: 19, weight: .bold))
                            .symbolEffect(.bounce, value: isSelected && !reduceMotion ? bounces : 0)
                            .frame(height: 22)
                        Text(tab.title)
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .accessibilityHidden(true)
                    .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textMuted)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background {
                        if isSelected {
                            Capsule().fill(Color.ma.primary)
                                .matchedGeometryEffect(id: "pill", in: pill)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                // The bar can't grow, so a long press shows the tab big for people who need it.
                .accessibilityShowsLargeContentViewer {
                    Label(tab.title, systemImage: tab.icon)
                }
                // One element for each tab, without the name of its icon.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(6)
        .cardSurface(radius: 32)
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .frame(maxWidth: 460)
        .padding(.horizontal, MASpacing.lg)
        .motion(.spring(duration: 0.35, bounce: 0.25), value: selection)
        .onChange(of: selection) { bounces += 1 }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
    }
}

extension View {
    // Apple's bar on iPad and our own on iPhone.
    func hidesTabBar() -> some View {
        modifier(HidesTabBar())
    }
}

private struct HidesTabBar: ViewModifier {
    @Environment(TabBarState.self) private var bar: TabBarState?

    func body(content: Content) -> some View {
        content
            .toolbar(.hidden, for: .tabBar)
            .onAppear { bar?.hiddenBy += 1 }
            .onDisappear { bar?.hiddenBy -= 1 }
    }
}
