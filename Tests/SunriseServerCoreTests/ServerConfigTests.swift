//
//  ServerConfigTests.swift
//  SunriseServerCoreTests
//

import Foundation
import Testing
@testable import SunriseServerCore

struct ServerConfigTests {
    let appSupport = URL(fileURLWithPath: "/tmp/AppSupport")

    @Test func usesDefaults() throws {
        let config = try ServerConfig.load(environment: [:], applicationSupport: appSupport)
        #expect(config == ServerConfig(
            host: "0.0.0.0",
            port: 50051,
            databasePath: "/tmp/AppSupport/Sunrise-Server/sunrise.sqlite3"
        ))
    }

    @Test func readsEnvironment() throws {
        let config = try ServerConfig.load(
            environment: ["SUNRISE_HOST": "100.64.0.1", "SUNRISE_PORT": "60000", "SUNRISE_DB_PATH": "/data/test.sqlite3"],
            applicationSupport: appSupport
        )
        #expect(config == ServerConfig(host: "100.64.0.1", port: 60000, databasePath: "/data/test.sqlite3"))
    }

    @Test(arguments: ["0", "65536", "-1", "abc", ""])
    func rejectsInvalidPort(_ value: String) {
        #expect(throws: ServerConfig.ConfigError.invalidPort(value)) {
            try ServerConfig.load(environment: ["SUNRISE_PORT": value], applicationSupport: appSupport)
        }
    }

    @Test(arguments: ["localhost", "256.0.0.1", "1.2.3", "1.2.3.4.5", "", "1..2.3", "１.2.3.4"])
    func rejectsInvalidHost(_ value: String) {
        #expect(throws: ServerConfig.ConfigError.invalidHost(value)) {
            try ServerConfig.load(environment: ["SUNRISE_HOST": value], applicationSupport: appSupport)
        }
    }
}
