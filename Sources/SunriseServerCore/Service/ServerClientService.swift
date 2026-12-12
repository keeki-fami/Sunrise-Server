//
//  ServerClientService.swift
//  SunriseServerCore
//
//  クライアント（Sunrise-Client）からの RPC（proto/server-client/server-client.proto）の実装。
//

import Foundation
import GRPCCore
import os
import SwiftProtobuf

struct ServerClientService: Sunrise_ServerClient_ServerClient.SimpleServiceProtocol {
    private let repository: any TimerRepository
    private let device: any DeviceClient
    private let now: @Sendable () -> Date
    private let calendar: Calendar
    private let logger = Logger(subsystem: "Sunrise-Server", category: "ServerClientService")

    init(
        repository: any TimerRepository,
        device: any DeviceClient,
        now: @escaping @Sendable () -> Date = { Date() },
        calendar: Calendar = .current
    ) {
        self.repository = repository
        self.device = device
        self.now = now
        self.calendar = calendar
    }

    // MARK: - タイマー

    /// タイマー設定を保存する。次のタイマー時刻が変わった場合はデバイスへ送信する。
    func setTimer(
        request: Sunrise_ServerClient_SetTimerRequest,
        context: ServerContext
    ) async throws -> Sunrise_ServerClient_SetTimerResponse {
        let timers: [DayTimer]
        do {
            timers = try TimerConverter.fromProtos(request.timerData)
        } catch {
            throw RPCError(code: .invalidArgument, message: error.description)
        }

        let (before, after) = try await withDatabase {
            let before = nextTimer(in: try await repository.loadAll())
            try await repository.save(timers)
            let after = nextTimer(in: try await repository.loadAll())
            return (before, after)
        }

        if before != after {
            do {
                try await device.sendNextTimer(after)
            } catch {
                // タイマーの保存自体は完了しているため、クライアントには成功を返す。
                // TODO: デバイスとの通信が決まり次第、送信に失敗した場合の扱い（再送・エラーを返すか）を決める
                logger.warning("Failed to send next timer to device: \(String(describing: error), privacy: .public)")
            }
        }

        var response = Sunrise_ServerClient_SetTimerResponse()
        response.code = .ok()
        return response
    }

    /// 保存されている曜日ごとのタイマー設定を返す。
    func getTimer(
        request: Google_Protobuf_Empty,
        context: ServerContext
    ) async throws -> Sunrise_ServerClient_GetTimerResponse {
        let timers = try await withDatabase { try await repository.loadAll() }
        var response = Sunrise_ServerClient_GetTimerResponse()
        response.code = .ok()
        response.timerData = timers.map(TimerConverter.toProto)
        return response
    }

    /// 次に動作するタイマーを返す。動作するタイマーがない場合は timer を設定しない。
    func nextTimer(
        request: Google_Protobuf_Empty,
        context: ServerContext
    ) async throws -> Sunrise_ServerClient_NextTimerResponse {
        let timers = try await withDatabase { try await repository.loadAll() }
        var response = Sunrise_ServerClient_NextTimerResponse()
        response.code = .ok()
        if let next = nextTimer(in: timers) {
            response.timer = TimerConverter.toProto(next)
        }
        return response
    }

    // MARK: - デバイス操作

    func openCurtain(
        request: Google_Protobuf_Empty,
        context: ServerContext
    ) async throws -> Sunrise_ServerClient_OpenCurtainResponse {
        var response = Sunrise_ServerClient_OpenCurtainResponse()
        response.code = await callDevice { try await device.openCurtain() }
        return response
    }

    func closeCurtain(
        request: Google_Protobuf_Empty,
        context: ServerContext
    ) async throws -> Sunrise_ServerClient_CloseCurtainResponse {
        var response = Sunrise_ServerClient_CloseCurtainResponse()
        response.code = await callDevice { try await device.closeCurtain() }
        return response
    }

    func getBattery(
        request: Google_Protobuf_Empty,
        context: ServerContext
    ) async throws -> Sunrise_ServerClient_GetBatteryResponse {
        var response = Sunrise_ServerClient_GetBatteryResponse()
        var battery: String?
        response.code = await callDevice { battery = try await device.getBattery() }
        if let battery {
            response.battery = battery
        }
        return response
    }

    // MARK: - Private

    private func nextTimer(in timers: [DayTimer]) -> DayTimer? {
        NextTimerCalculator.next(from: timers, now: now(), calendar: calendar)
    }

    /// DB の処理を行い、失敗した場合は詳細をログに残してクライアントには internal エラーを返す。
    private func withDatabase<T>(_ body: () async throws -> T) async throws -> T {
        do {
            return try await body()
        } catch {
            logger.error("Database error: \(String(describing: error), privacy: .public)")
            throw RPCError(code: .internalError, message: "データベースの処理に失敗しました")
        }
    }

    /// デバイスへの操作を行い、結果をエラーコードに変換する。
    /// デバイスの処理に失敗した場合は ERRORCODE_DEVICENOTACTIVATE を返す。
    private func callDevice(_ body: () async throws -> Void) async -> Sunrise_Error_SunriseError {
        var result = Sunrise_Error_SunriseError()
        do {
            try await body()
            result.code = .ok
        } catch {
            logger.warning("Device error: \(String(describing: error), privacy: .public)")
            result.code = .devicenotactivate
            result.description_p = "デバイスから応答がありません"
        }
        return result
    }
}

extension Sunrise_Error_SunriseError {
    /// 成功を表すエラーコード
    static func ok() -> Sunrise_Error_SunriseError {
        var error = Sunrise_Error_SunriseError()
        error.code = .ok
        return error
    }
}
