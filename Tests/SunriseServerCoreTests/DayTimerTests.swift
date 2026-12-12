//
//  DayTimerTests.swift
//  SunriseServerCoreTests
//

import Testing
@testable import SunriseServerCore

struct DayTimerTests {
    @Test func weekdayRawValueMatchesProtoAndCalendar() {
        for weekday in Weekday.allCases {
            #expect(weekday.rawValue == weekday.proto.rawValue)
            #expect(Weekday(proto: weekday.proto) == weekday)
        }
        // Calendar の weekday は日曜 = 1
        #expect(testCalendar.component(.weekday, from: date(2026, 12, 13, 0, 0)) == Weekday.sunday.rawValue)
    }

    @Test func convertsValidProto() throws {
        let result = try TimerConverter.fromProto(protoTimer(.monday, 7, 30, isValid: true))
        #expect(result == timer(.monday, 7, 30, isOff: true))
    }

    @Test func toProtoRoundTrip() throws {
        let original = timer(.saturday, 23, 59, isOff: true)
        #expect(try TimerConverter.fromProto(TimerConverter.toProto(original)) == original)
    }

    @Test(arguments: [Sunrise_Type_WeekDay.unspecified, .UNRECOGNIZED(8)])
    func rejectsInvalidWeekday(_ day: Sunrise_Type_WeekDay) {
        #expect(throws: TimerValidationError.invalidWeekday) {
            try TimerConverter.fromProto(protoTimer(day, 7, 0))
        }
    }

    @Test(arguments: [(Int32(24), Int32(0)), (-1, 0), (0, 60), (0, -1)])
    func rejectsInvalidTime(_ time: (Int32, Int32)) {
        #expect(throws: TimerValidationError.invalidTime) {
            try TimerConverter.fromProto(protoTimer(.monday, time.0, time.1))
        }
    }

    @Test func acceptsBoundaryTimes() throws {
        #expect(try TimerConverter.fromProto(protoTimer(.monday, 0, 0)).hour == 0)
        #expect(try TimerConverter.fromProto(protoTimer(.monday, 23, 59)).minute == 59)
    }

    @Test func rejectsDuplicateWeekday() {
        #expect(throws: TimerValidationError.duplicateWeekday) {
            try TimerConverter.fromProtos([protoTimer(.monday, 7, 0), protoTimer(.monday, 8, 0)])
        }
    }

    @Test func convertsList() throws {
        let result = try TimerConverter.fromProtos([protoTimer(.monday, 7, 0), protoTimer(.tuesday, 8, 0)])
        #expect(result == [timer(.monday, 7, 0), timer(.tuesday, 8, 0)])
        #expect(try TimerConverter.fromProtos([]).isEmpty)
    }
}
