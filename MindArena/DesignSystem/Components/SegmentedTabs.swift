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
                        .font(MAFont.body.weight(.bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .foregroundStyle(isSelected ? Color.ma.textOnPrimary : Color.ma.textPrimary)
                        .background(isSelected ? Color.ma.primary : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.pressable)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(MASpacing.xs)
        .background(Color.ma.bgHighlight, in: RoundedRectangle(cornerRadius: MARadius.md, style: .continuous))
    }
}
