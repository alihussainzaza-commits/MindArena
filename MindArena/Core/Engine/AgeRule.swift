//
//  AgeRule.swift
//  MindArena
//

import Foundation

// The minimum age, worked out from the date of birth. firestore.rules checks it too.
enum AgeRule {
    static let minimumAge = 9

    // Always the Gregorian calendar, because years are shorter in some other calendars.
    private static var calendar: Calendar { Calendar(identifier: .gregorian) }

    static var earliest: Date {
        calendar.date(from: DateComponents(year: 1901, month: 1, day: 1)) ?? .distantPast
    }

    // Where the date wheel starts, so nobody has to scroll back from today.
    static var pickerStart: Date {
        calendar.date(from: DateComponents(year: 2005, month: 1, day: 1)) ?? .now
    }

    static func age(bornOn birthDate: Date, today: Date = .now) -> Int {
        calendar.dateComponents([.year], from: calendar.startOfDay(for: birthDate), to: today).year ?? 0
    }

    // False while no date is picked.
    static func isOldEnough(_ birthDate: Date?, today: Date = .now) -> Bool {
        guard let birthDate else { return false }
        return age(bornOn: birthDate, today: today) >= minimumAge
    }

    // The picked day at noon UTC, so the saved day is the same in every time zone.
    static func savedDate(_ birthDate: Date) -> Date {
        let day = calendar.dateComponents([.year, .month, .day], from: birthDate)
        var utc = calendar
        utc.timeZone = .gmt
        return utc.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12)) ?? birthDate
    }
}
