//
//  AvatarInitials.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Round avatar showing the user's initials, e.g. "AM".
struct AvatarInitials: View {
    let name: String
    var size: CGFloat = 44
    var tint: Color = Color.ma.primary

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init)
        return letters.joined().uppercased()
    }

    var body: some View {
        Text(initials.isEmpty ? "?" : initials)
            .font(.system(size: size * 0.4, weight: .bold))
            .foregroundStyle(Color.ma.textOnPrimary)
            .frame(width: size, height: size)
            .background(tint)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}
