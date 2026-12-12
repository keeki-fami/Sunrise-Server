//
//  SunriseServerApp.swift
//  SunriseServerCore
//
//  設定の読み込みと gRPC サーバの起動。
//

import Foundation
import GRPCCore
import GRPCNIOTransportHTTP2
import os

/// サーバの設定。環境変数で変更できる。
struct ServerConfig: Equatable {
    static let defaultPort = 50051
    static let defaultHost = "0.0.0.0"

    var host: String
    var port: Int
    var databasePath: String

    enum ConfigError: Error, Equatable, CustomStringConvertible {
        case invalidPort(String)
        case invalidHost(String)

        var description: String {
            switch self {
            case .invalidPort(let value): return "SUNRISE_PORT が不正です: \(value)"
            case .invalidHost(let value): return "SUNRISE_HOST が不正です（IPv4 アドレスを指定してください）: \(value)"
            }
        }
    }

    /// 環境変数から設定を読み込む。
    /// - SUNRISE_HOST: 待ち受ける IPv4 アドレス（既定: 0.0.0.0）
    /// - SUNRISE_PORT: 待ち受けるポート番号（既定: 50051）
    /// - SUNRISE_DB_PATH: SQLite ファイルのパス（既定: ~/Library/Application Support/Sunrise-Server/sunrise.sqlite3）
    static func load(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        applicationSupport: URL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    ) throws -> ServerConfig {
        let host = environment["SUNRISE_HOST"] ?? defaultHost
        guard isIPv4(host) else { throw ConfigError.invalidHost(host) }

        var port = defaultPort
        if let value = environment["SUNRISE_PORT"] {
            guard let parsed = Int(value), (1...65535).contains(parsed) else {
                throw ConfigError.invalidPort(value)
            }
            port = parsed
        }

        let databasePath = environment["SUNRISE_DB_PATH"]
            ?? applicationSupport.appendingPathComponent("Sunrise-Server/sunrise.sqlite3").path
        return ServerConfig(host: host, port: port, databasePath: databasePath)
    }

    private static func isIPv4(_ value: String) -> Bool {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        return parts.count == 4 && parts.allSatisfy { part in
            !part.isEmpty && part.count <= 3 && part.allSatisfy(\.isASCII) && part.allSatisfy(\.isNumber)
                && Int(part).map { (0...255).contains($0) } == true
        }
    }
}

public enum SunriseServerApp {
    private static let logger = Logger(subsystem: "Sunrise-Server", category: "App")

    /// 設定を読み込み、gRPC サーバを起動する。サーバが停止するまで戻らない。
    public static func run() async throws {
        let config = try ServerConfig.load()

        let directory = URL(fileURLWithPath: config.databasePath).deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let repository = try SQLiteTimerRepository(path: config.databasePath)

        // TODO: server-device.proto が決まり次第、実際にデバイスと通信する DeviceClient に差し替える
        let service = ServerClientService(repository: repository, device: UnimplementedDeviceClient())

        // クライアントとは Tailscale（暗号化された VPN）経由で通信するため、gRPC 自体は平文で待ち受ける
        let server = GRPCServer(
            transport: .http2NIOPosix(
                address: .ipv4(host: config.host, port: config.port),
                transportSecurity: .plaintext
            ),
            services: [service]
        )

        try await withThrowingDiscardingTaskGroup { group in
            group.addTask { try await server.serve() }
            if let address = try await server.listeningAddress {
                logger.notice("Sunrise-Server listening on \(String(describing: address), privacy: .public)")
                print("Sunrise-Server listening on \(address)")
                fflush(stdout)
            }
        }
    }
}
