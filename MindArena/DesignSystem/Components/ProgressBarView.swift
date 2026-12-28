//
//  ProgressBarView.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Thin bar for showing XP / level progress. Value goes from 0 to 1.
struct ProgressBarView: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.ma.bgHighlight)
                Capsule()
                    .fill(Color.ma.highlight)
                    .frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 10)
        .accessibilityValue("\(Int(min(max(value, 0), 1) * 100)) percent")
    }
}
