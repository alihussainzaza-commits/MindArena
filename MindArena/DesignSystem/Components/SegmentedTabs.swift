//
//  SegmentedTabs.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

// Tab-style picker, e.g. Weekly / All time / Friends.
struct SegmentedTabs<T: Hashable>: View {
    let options: [T]
    let titleFor: (T) -> String
    @Binding var selection: T

    var body: some View {
        HStack(spacing: MASpacing.xs) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button {
                    selection = option
                } label: {
                    Text(titleFor(option))
                        .font(MAFont.caption.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, MASpacing.sm)
                        .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textMuted)
                        .background(isSelected ? Color.ma.primary : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: MARadius.sm, style: .continuous))
                }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(MASpacing.xs)
        .background(Color.ma.bgSurface)
        .clipShape(RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: MARadius.md, style: .continuous)
                .stroke(Color.ma.borderInk, lineWidth: 1)
        )
    }
}
