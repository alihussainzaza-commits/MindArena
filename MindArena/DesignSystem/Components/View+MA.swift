//
//  View+MA.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI

extension View {
    // Fills the screen with the base background colour.
    func maScreenBackground() -> some View {
        self.background(Color.ma.bgBase.ignoresSafeArea())
    }

    // Keeps content a readable width and centres it on big screens like iPad.
    func maReadableWidth() -> some View {
        self.frame(maxWidth: MASpacing.readableWidth)
            .frame(maxWidth: .infinity)
    }
}
