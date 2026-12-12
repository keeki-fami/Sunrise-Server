//
//  TimerRepositoryTests.swift
//  SunriseServerCoreTests
//

import Foundation
import Testing
@testable import SunriseServerCore

struct TimerRepositoryTests {
    @Test func emptyDatabaseReturnsNoTimers() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        #expect(try await repository.loadAll().isEmpty)
    }

    @Test func savesAndLoadsInWeekdayOrder() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        try await repository.save([timer(.saturday, 9, 15), timer(.sunday, 6, 0, isOff: true), timer(.wednesday, 23, 59)])
        #expect(try await repository.loadAll() == [
            timer(.sunday, 6, 0, isOff: true),
            timer(.wednesday, 23, 59),
            timer(.saturday, 9, 15),
        ])
    }

    @Test func overwritesSameWeekday() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        try await repository.save([timer(.monday, 7, 0), timer(.tuesday, 7, 0)])
        try await repository.save([timer(.monday, 8, 30, isOff: true)])
        #expect(try await repository.loadAll() == [timer(.monday, 8, 30, isOff: true), timer(.tuesday, 7, 0)])
    }

    @Test func rollsBackWhenValueViolatesConstraint() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        try await repository.save([timer(.monday, 7, 0)])
        // 検証をすり抜けた不正値は CHECK 制約で拒否され、同じ呼び出しの他の行も保存されない
        await #expect(throws: SQLiteError.self) {
            try await repository.save([timer(.tuesday, 8, 0), timer(.wednesday, 24, 0)])
        }
        #expect(try await repository.loadAll() == [timer(.monday, 7, 0)])
    }

    @Test func persistsToFile() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let path = directory.appendingPathComponent("test.sqlite3").path

        do {
            let repository = try SQLiteTimerRepository(path: path)
            try await repository.save([timer(.friday, 6, 45)])
        }
        let reopened = try SQLiteTimerRepository(path: path)
        #expect(try await reopened.loadAll() == [timer(.friday, 6, 45)])
    }

    @Test func failsToOpenInvalidPath() {
        #expect(throws: SQLiteError.self) {
            try SQLiteTimerRepository(path: "/nonexistent-directory-for-test/test.sqlite3")
        }
    }
}
