//
//  TestSupport.swift
//  SunriseServerCoreTests
//

import Foundation
import GRPCCore
@testable import SunriseServerCore

/// タイムゾーンを固定したカレンダー（実行環境に左右されないようにする）
let testCalendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo")!
    return calendar
}()

/// 2026-12-13 は日曜日
func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ second: Int = 0) -> Date {
    testCalendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
}

func timer(_ weekday: Weekday, _ hour: Int, _ minute: Int, isOff: Bool = false) -> DayTimer {
    DayTimer(weekday: weekday, hour: hour, minute: minute, isOff: isOff)
}

func protoTimer(_ day: Sunrise_Type_WeekDay, _ hour: Int32, _ minute: Int32, isValid: Bool = false) -> Sunrise_Type_SingleTimer {
    var proto = Sunrise_Type_SingleTimer()
    proto.day = day
    proto.hour = hour
    proto.minute = minute
    proto.isValid = isValid
    return proto
}

func makeContext() -> ServerContext {
    ServerContext(
        descriptor: Sunrise_ServerClient_ServerClient.Method.SetTimer.descriptor,
        remotePeer: "test",
        localPeer: "test",
        cancellation: .init()
    )
}

struct TestError: Error {}

/// デバイスのモック。呼び出しを記録し、指定されたエラーを投げる。
actor MockDeviceClient: DeviceClient {
    var error: (any Error)?
    var battery = "80"
    private(set) var openCount = 0
    private(set) var closeCount = 0
    private(set) var sentTimers: [DayTimer?] = []

    init(error: (any Error)? = nil) {
        self.error = error
    }

    func openCurtain() async throws {
        openCount += 1
        if let error { throw error }
    }

    func closeCurtain() async throws {
        closeCount += 1
        if let error { throw error }
    }

    func getBattery() async throws -> String {
        if let error { throw error }
        return battery
    }

    func sendNextTimer(_ timer: DayTimer?) async throws {
        sentTimers.append(timer)
        if let error { throw error }
    }
}

/// 常に失敗する TimerRepository（DB 障害の確認用）
struct FailingTimerRepository: TimerRepository {
    func loadAll() async throws -> [DayTimer] { throw SQLiteError(code: 1, message: "failure") }
    func save(_ timers: [DayTimer]) async throws { throw SQLiteError(code: 1, message: "failure") }
}
