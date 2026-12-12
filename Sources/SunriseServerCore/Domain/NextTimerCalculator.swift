//
//  NextTimerCalculator.swift
//  SunriseServerCore
//
//  保存されているタイマーから、次に動作するタイマーを求める。
//

import Foundation

enum NextTimerCalculator {
    /// `now` より後（同時刻は含まない）で最も早く動作するタイマーを返す。
    /// オフになっているタイマーは対象外。対象がない場合は nil。
    static func next(
        from timers: [DayTimer],
        now: Date,
        calendar: Calendar = .current
    ) -> DayTimer? {
        var best: (timer: DayTimer, date: Date)?
        for timer in timers where !timer.isOff {
            let components = DateComponents(hour: timer.hour, minute: timer.minute, second: 0, weekday: timer.weekday.rawValue)
            // 夏時間などで存在しない時刻の場合は、その直後の時刻とみなす
            guard let date = calendar.nextDate(after: now, matching: components, matchingPolicy: .nextTime) else {
                continue
            }
            if best == nil || date < best!.date {
                best = (timer, date)
            }
        }
        return best?.timer
    }
}
