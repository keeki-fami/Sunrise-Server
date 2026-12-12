//
//  NextTimerCalculatorTests.swift
//  SunriseServerCoreTests
//

import Foundation
import Testing
@testable import SunriseServerCore

struct NextTimerCalculatorTests {
    // 2026-12-13（日）10:00
    let sundayMorning = date(2026, 12, 13, 10, 0)

    private func next(_ timers: [DayTimer], now: Date) -> DayTimer? {
        NextTimerCalculator.next(from: timers, now: now, calendar: testCalendar)
    }

    @Test func returnsNilWhenNoTimers() {
        #expect(next([], now: sundayMorning) == nil)
    }

    @Test func returnsNilWhenAllOff() {
        let timers = Weekday.allCases.map { timer($0, 7, 0, isOff: true) }
        #expect(next(timers, now: sundayMorning) == nil)
    }

    @Test func returnsLaterTimeOnSameDay() {
        let timers = [timer(.sunday, 11, 0), timer(.monday, 7, 0)]
        #expect(next(timers, now: sundayMorning) == timer(.sunday, 11, 0))
    }

    @Test func skipsEarlierTimeOnSameDay() {
        let timers = [timer(.sunday, 9, 0), timer(.monday, 7, 0)]
        #expect(next(timers, now: sundayMorning) == timer(.monday, 7, 0))
    }

    @Test func sameDayEarlierTimeIsNextWeekWhenOnlyTimer() {
        #expect(next([timer(.sunday, 9, 0)], now: sundayMorning) == timer(.sunday, 9, 0))
    }

    @Test func exactCurrentTimeIsNotNext() {
        let timers = [timer(.sunday, 10, 0), timer(.monday, 7, 0)]
        #expect(next(timers, now: sundayMorning) == timer(.monday, 7, 0))
    }

    @Test func oneMinuteLaterIsNext() {
        let timers = [timer(.sunday, 10, 1), timer(.monday, 7, 0)]
        #expect(next(timers, now: sundayMorning) == timer(.sunday, 10, 1))
    }

    @Test func wrapsAroundWeekend() {
        // 2026-12-19（土）23:00 → 日曜 6:00 が次
        let saturdayNight = date(2026, 12, 19, 23, 0)
        let timers = [timer(.sunday, 6, 0), timer(.friday, 7, 0)]
        #expect(next(timers, now: saturdayNight) == timer(.sunday, 6, 0))
    }

    @Test func skipsOffTimer() {
        let timers = [timer(.sunday, 11, 0, isOff: true), timer(.tuesday, 7, 0)]
        #expect(next(timers, now: sundayMorning) == timer(.tuesday, 7, 0))
    }

    @Test func picksEarliestRegardlessOfOrder() {
        let timers = [timer(.saturday, 7, 0), timer(.wednesday, 7, 0), timer(.monday, 8, 0), timer(.monday, 7, 59)]
        // 同じ曜日の重複は保存時に弾かれるが、計算自体は最も早いものを返す
        #expect(next(timers, now: sundayMorning) == timer(.monday, 7, 59))
    }
}
