//
//  TimerRepository.swift
//  SunriseServerCore
//
//  曜日ごとのタイマー設定の永続化（SQLite）。
//

import Foundation
import SQLite3

/// タイマー設定の保存先。テストでモックに差し替えられるよう protocol にしている。
protocol TimerRepository: Sendable {
    /// 保存されているタイマー設定をすべて取得する（日曜〜土曜の順）
    func loadAll() async throws -> [DayTimer]
    /// タイマー設定を保存する。同じ曜日の設定は上書きする。すべて保存するか、何も保存しないかのどちらか。
    func save(_ timers: [DayTimer]) async throws
}

/// SQLite の操作で発生したエラー
struct SQLiteError: Error, CustomStringConvertible {
    let code: Int32
    let message: String

    var description: String { "SQLite error \(code): \(message)" }
}

/// SQLite を用いた TimerRepository。接続を1つだけ持ち、actor で直列にアクセスする。
actor SQLiteTimerRepository: TimerRepository {
    // deinit からも閉じられるよう nonisolated(unsafe) にしている。それ以外のアクセスは actor 内に限る。
    private nonisolated(unsafe) let db: OpaquePointer

    /// - Parameter path: DB ファイルのパス。":memory:" を指定するとメモリ上の DB を使う（テスト用）。
    init(path: String) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE
        let result = sqlite3_open_v2(path, &handle, flags, nil)
        guard result == SQLITE_OK, let handle else {
            let message = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "cannot open database"
            sqlite3_close(handle)
            throw SQLiteError(code: result, message: message)
        }
        db = handle
        try Self.execute(db, """
            CREATE TABLE IF NOT EXISTS day_timer (
                weekday INTEGER PRIMARY KEY CHECK (weekday BETWEEN 1 AND 7),
                hour    INTEGER NOT NULL CHECK (hour BETWEEN 0 AND 23),
                minute  INTEGER NOT NULL CHECK (minute BETWEEN 0 AND 59),
                is_off  INTEGER NOT NULL CHECK (is_off IN (0, 1))
            );
            """)
    }

    deinit {
        sqlite3_close(db)
    }

    func loadAll() throws -> [DayTimer] {
        let statement = try prepare("SELECT weekday, hour, minute, is_off FROM day_timer ORDER BY weekday;")
        defer { sqlite3_finalize(statement) }

        var timers: [DayTimer] = []
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { break }
            guard step == SQLITE_ROW else { throw lastError(step) }
            // CHECK 制約により範囲内であることは保証されているが、念のため不正な行は読み飛ばす
            guard let weekday = Weekday(rawValue: Int(sqlite3_column_int(statement, 0))) else { continue }
            timers.append(DayTimer(
                weekday: weekday,
                hour: Int(sqlite3_column_int(statement, 1)),
                minute: Int(sqlite3_column_int(statement, 2)),
                isOff: sqlite3_column_int(statement, 3) != 0
            ))
        }
        return timers
    }

    func save(_ timers: [DayTimer]) throws {
        try Self.execute(db, "BEGIN IMMEDIATE TRANSACTION;")
        do {
            // 値はすべてバインドし、SQL 文に直接埋め込まない
            let statement = try prepare("""
                INSERT INTO day_timer (weekday, hour, minute, is_off) VALUES (?, ?, ?, ?)
                ON CONFLICT(weekday) DO UPDATE SET hour = excluded.hour, minute = excluded.minute, is_off = excluded.is_off;
                """)
            defer { sqlite3_finalize(statement) }
            for timer in timers {
                sqlite3_reset(statement)
                sqlite3_clear_bindings(statement)
                sqlite3_bind_int(statement, 1, Int32(timer.weekday.rawValue))
                sqlite3_bind_int(statement, 2, Int32(timer.hour))
                sqlite3_bind_int(statement, 3, Int32(timer.minute))
                sqlite3_bind_int(statement, 4, timer.isOff ? 1 : 0)
                let step = sqlite3_step(statement)
                guard step == SQLITE_DONE else { throw lastError(step) }
            }
            try Self.execute(db, "COMMIT;")
        } catch {
            try? Self.execute(db, "ROLLBACK;")
            throw error
        }
    }

    private func prepare(_ sql: String) throws -> OpaquePointer {
        var statement: OpaquePointer?
        let result = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
        guard result == SQLITE_OK, let statement else {
            sqlite3_finalize(statement)
            throw lastError(result)
        }
        return statement
    }

    private func lastError(_ code: Int32) -> SQLiteError {
        SQLiteError(code: code, message: String(cString: sqlite3_errmsg(db)))
    }

    private static func execute(_ db: OpaquePointer, _ sql: String) throws {
        let result = sqlite3_exec(db, sql, nil, nil, nil)
        guard result == SQLITE_OK else {
            throw SQLiteError(code: result, message: String(cString: sqlite3_errmsg(db)))
        }
    }
}
