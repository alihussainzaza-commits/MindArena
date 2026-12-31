//
//  ConnectionNoticeTests.swift
//  MindArenaTests
//
//  Created by Mohamed Naeem Marhoon on 31/12/2026.
//

import Foundation
import Testing
@testable import MindArena

// The banner that tells the room when another player drops or comes back.
@MainActor
struct ConnectionNoticeTests {
    typealias Entry = RoomPresenceWatcher.Entry

    private let start = Date(timeIntervalSince1970: 1_000_000)
    private let sara = RoomPlayer(id: "sara", nickname: "Sara", level: 1)
    private let omar = RoomPlayer(id: "omar", nickname: "Omar", level: 1)
    private let lina = RoomPlayer(id: "lina", nickname: "Lina", level: 1)
    private let me = RoomPlayer(id: "me", nickname: "Me", level: 1)

    private func texts(_ notices: inout ConnectionNotices, _ entries: [String: Entry],
                       players: [RoomPlayer]? = nil, removed: Set<String> = [], myId: String = "me",
                       isEnded: Bool = false, at seconds: TimeInterval) -> [String] {
        notices.update(entries: entries, players: players ?? [me, sara, omar], removedIDs: removed,
                       hostId: "host", myId: myId, isEnded: isEnded,
                       now: start.addingTimeInterval(seconds)).map(\.text)
    }

    private var offline: Entry { Entry(online: false, disconnectedAt: start) }
    private var online: Entry { Entry(online: true) }

    @Test func lostConnectionWaitsTwoSeconds() {
        var notices = ConnectionNotices()
        #expect(texts(&notices, ["sara": offline], at: 0).isEmpty)
        #expect(texts(&notices, ["sara": offline], at: 1.5).isEmpty)
        #expect(texts(&notices, ["sara": offline], at: 2) == ["Sara lost connection"])
        // It stays until she's back or has left.
        #expect(texts(&notices, ["sara": offline], at: 30) == ["Sara lost connection"])
    }

    @Test func shortDropSaysNothing() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["sara": offline], at: 0)
        #expect(texts(&notices, ["sara": online], at: 1).isEmpty)
        #expect(texts(&notices, ["sara": online], at: 2).isEmpty)
    }

    @Test func backOnlineOnceAndOnlyAfterLost() {
        var notices = ConnectionNotices()
        // Online from the start is never "back online".
        #expect(texts(&notices, ["sara": online], at: 0).isEmpty)
        _ = texts(&notices, ["sara": offline], at: 1)
        _ = texts(&notices, ["sara": offline], at: 3)
        #expect(texts(&notices, ["sara": online], at: 4) == ["Sara is back online"])
        #expect(texts(&notices, ["sara": online], at: 6.5) == ["Sara is back online"])
        // Gone after 3 seconds, and not shown again.
        #expect(texts(&notices, ["sara": online], at: 7).isEmpty)
        #expect(texts(&notices, ["sara": online], at: 20).isEmpty)
    }

    @Test func removedEntryIsNotBackOnline() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["sara": offline], at: 0)
        #expect(texts(&notices, ["sara": offline], at: 2) == ["Sara lost connection"])
        // She left on purpose, so the entry is gone: the banner just goes away.
        #expect(texts(&notices, [:], at: 3).isEmpty)
        #expect(texts(&notices, [:], at: 4).isEmpty)
    }

    @Test func removedPlayerSaysNothing() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["sara": offline], at: 0)
        _ = texts(&notices, ["sara": offline], at: 2)
        #expect(texts(&notices, ["sara": online], removed: ["sara"], at: 3).isEmpty)
    }

    @Test func fortyFiveSecondsIsLeft() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["sara": offline], at: 0)
        #expect(texts(&notices, ["sara": offline], at: 44) == ["Sara lost connection"])
        #expect(texts(&notices, ["sara": offline], at: 46) == ["Sara left the game"])
        #expect(texts(&notices, ["sara": offline], at: 48.5) == ["Sara left the game"])
        #expect(texts(&notices, ["sara": offline], at: 49.5).isEmpty)
    }

    @Test func hostMarkingThePlayerLeftIsLeft() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["sara": offline], at: 0)
        _ = texts(&notices, ["sara": offline], at: 2)
        var gone = sara
        gone.connection = .left
        #expect(texts(&notices, ["sara": offline], players: [me, gone, omar], at: 3) == ["Sara left the game"])
    }

    @Test func nothingAboutMyself() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["me": offline], at: 0)
        #expect(texts(&notices, ["me": offline], at: 5).isEmpty)
        #expect(texts(&notices, ["me": online], at: 6).isEmpty)
    }

    @Test func severalPlayersShareOneBanner() {
        var notices = ConnectionNotices()
        let two = ["sara": offline, "omar": offline]
        _ = texts(&notices, two, at: 0)
        #expect(texts(&notices, two, at: 2) == ["Sara and Omar lost connection"])

        var many = ConnectionNotices()
        let three = ["sara": offline, "omar": offline, "lina": offline]
        _ = texts(&many, three, players: [me, sara, omar, lina], at: 0)
        #expect(texts(&many, three, players: [me, sara, omar, lina], at: 2) == ["3 players lost connection"])
    }

    @Test func oldBeatCountsAsOfflineAndNoBeatDoesNot() {
        var notices = ConnectionNotices()
        let stale = Entry(online: true, lastBeat: start)
        let noBeat = Entry(online: true)
        _ = texts(&notices, ["sara": stale, "omar": noBeat], at: 16)
        #expect(texts(&notices, ["sara": stale, "omar": noBeat], at: 18) == ["Sara lost connection"])

        // A fresh beat is fine.
        var fresh = ConnectionNotices()
        let recent = Entry(online: true, lastBeat: start.addingTimeInterval(10))
        _ = texts(&fresh, ["sara": recent], at: 16)
        #expect(texts(&fresh, ["sara": recent], at: 18).isEmpty)
    }

    @Test func demoPlayerWithoutEntryIsOnline() {
        var notices = ConnectionNotices()
        let demo = RoomPlayer(id: "demo_1", nickname: "Demo", level: 1)
        _ = texts(&notices, [:], players: [me, demo], at: 0)
        #expect(texts(&notices, [:], players: [me, demo], at: 10).isEmpty)
    }

    @Test func hostOnlyGetsBackOnline() {
        var notices = ConnectionNotices()
        // "Host offline" is already shown by the question screen.
        _ = texts(&notices, ["host": offline], at: 0)
        #expect(texts(&notices, ["host": offline], at: 5).isEmpty)
        #expect(texts(&notices, ["host": online], at: 6) == ["The host is back online"])
    }

    @Test func nothingAfterTheGameEnds() {
        var notices = ConnectionNotices()
        _ = texts(&notices, ["sara": offline], at: 0)
        #expect(texts(&notices, ["sara": offline], isEnded: true, at: 3).isEmpty)
    }
}
