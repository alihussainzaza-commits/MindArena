//
//  GameFlowTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// Leaving, answering and showing the result on the question screens.
@MainActor
struct GameFlowTests {
    // The leave sheet says what really happens in each mode.
    @Test func leaveMessageFollowsTheMode() {
        #expect(LeaveGameSheet.liveRoomMessage(isLive: true).contains("can't come back"))
        #expect(LeaveGameSheet.liveRoomMessage(isLive: false) == "This match won't be saved.")
    }
}
