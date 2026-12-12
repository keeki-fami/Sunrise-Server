//
//  DayTimer.swift
//  SunriseServerCore
//
//  曜日ごとのタイマーと、protobuf の型（Sunrise_Type_SingleTimer）との変換。
//

import Foundation

/// 曜日。rawValue は proto の WeekDay および Foundation の Calendar の weekday と同じ（日曜 = 1 〜 土曜 = 7）。
enum Weekday: Int, CaseIterable, Sendable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    var proto: Sunrise_Type_WeekDay {
        switch self {
        case .sunday: return .sunday
        case .monday: return .monday
        case .tuesday: return .tuesday
        case .wednesday: return .wednesday
        case .thursday: return .thursday
        case .friday: return .friday
        case .saturday: return .saturday
        }
    }

    /// protobuf の曜日から変換する。未指定・未知の値の場合は nil。
    init?(proto: Sunrise_Type_WeekDay) {
        switch proto {
        case .sunday: self = .sunday
        case .monday: self = .monday
        case .tuesday: self = .tuesday
        case .wednesday: self = .wednesday
        case .thursday: self = .thursday
        case .friday: self = .friday
        case .saturday: self = .saturday
        case .unspecified, .UNRECOGNIZED: return nil
        }
    }
}

/// 1つの曜日のタイマー設定
struct DayTimer: Equatable, Sendable {
    var weekday: Weekday
    var hour: Int
    var minute: Int
    /// true の場合、時刻を保持したまま、その曜日のタイマーをオフにする（proto の isValid に対応。クライアントと同じ扱い）
    var isOff: Bool
}

/// クライアントから受け取ったタイマーが不正な場合のエラー
enum TimerValidationError: Error, Equatable, CustomStringConvertible {
    case invalidWeekday
    case invalidTime
    case duplicateWeekday

    var description: String {
        switch self {
        case .invalidWeekday: return "曜日が不正です"
        case .invalidTime: return "時刻が不正です"
        case .duplicateWeekday: return "曜日が重複しています"
        }
    }
}

/// DayTimer と protobuf の型の相互変換
enum TimerConverter {
    static func toProto(_ timer: DayTimer) -> Sunrise_Type_SingleTimer {
        var proto = Sunrise_Type_SingleTimer()
        proto.day = timer.weekday.proto
        proto.hour = Int32(timer.hour)
        proto.minute = Int32(timer.minute)
        proto.isValid = timer.isOff
        return proto
    }

    /// クライアントから受け取った値を検証して変換する
    static func fromProto(_ proto: Sunrise_Type_SingleTimer) throws(TimerValidationError) -> DayTimer {
        guard let weekday = Weekday(proto: proto.day) else {
            throw .invalidWeekday
        }
        guard (0...23).contains(proto.hour), (0...59).contains(proto.minute) else {
            throw .invalidTime
        }
        return DayTimer(weekday: weekday, hour: Int(proto.hour), minute: Int(proto.minute), isOff: proto.isValid)
    }

    /// 一覧を検証して変換する。1件でも不正な値や曜日の重複があればエラー。
    static func fromProtos(_ protos: [Sunrise_Type_SingleTimer]) throws(TimerValidationError) -> [DayTimer] {
        var seen = Set<Weekday>()
        var result: [DayTimer] = []
        for proto in protos {
            let timer = try fromProto(proto)
            guard seen.insert(timer.weekday).inserted else {
                throw .duplicateWeekday
            }
            result.append(timer)
        }
        return result
    }
}
