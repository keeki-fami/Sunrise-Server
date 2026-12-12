//
//  ServerClientServiceTests.swift
//  SunriseServerCoreTests
//

import Foundation
import GRPCCore
import SwiftProtobuf
import Testing
@testable import SunriseServerCore

struct ServerClientServiceTests {
    // 2026-12-13（日）10:00
    static let now = date(2026, 12, 13, 10, 0)

    private func makeService(
        repository: any TimerRepository,
        device: any DeviceClient = MockDeviceClient()
    ) -> ServerClientService {
        ServerClientService(repository: repository, device: device, now: { Self.now }, calendar: testCalendar)
    }

    private func setTimerRequest(_ timers: [Sunrise_Type_SingleTimer]) -> Sunrise_ServerClient_SetTimerRequest {
        var request = Sunrise_ServerClient_SetTimerRequest()
        request.timerData = timers
        return request
    }

    // MARK: - SetTimer

    @Test func setTimerSavesAndReturnsOK() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        let service = makeService(repository: repository)
        let response = try await service.setTimer(
            request: setTimerRequest([protoTimer(.monday, 7, 0), protoTimer(.tuesday, 8, 0, isValid: true)]),
            context: makeContext()
        )
        #expect(response.hasCode)
        #expect(response.code.code == .ok)
        #expect(try await repository.loadAll() == [timer(.monday, 7, 0), timer(.tuesday, 8, 0, isOff: true)])
    }

    @Test func setTimerRejectsInvalidInputWithoutSaving() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        let service = makeService(repository: repository)
        let invalidRequests = [
            [protoTimer(.monday, 7, 0), protoTimer(.tuesday, 24, 0)],
            [protoTimer(.monday, 7, 0), protoTimer(.unspecified, 7, 0)],
            [protoTimer(.monday, 7, 0), protoTimer(.monday, 8, 0)],
        ]
        for timers in invalidRequests {
            let error = await #expect(throws: RPCError.self) {
                try await service.setTimer(request: setTimerRequest(timers), context: makeContext())
            }
            #expect(error?.code == .invalidArgument)
        }
        #expect(try await repository.loadAll().isEmpty)
    }

    @Test func setTimerSendsNextTimerToDeviceWhenChanged() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        let device = MockDeviceClient()
        let service = makeService(repository: repository, device: device)

        _ = try await service.setTimer(request: setTimerRequest([protoTimer(.monday, 7, 0)]), context: makeContext())
        #expect(await device.sentTimers == [timer(.monday, 7, 0)])

        // 次のタイマーに影響しない変更（水曜）では送信しない
        _ = try await service.setTimer(request: setTimerRequest([protoTimer(.wednesday, 7, 0)]), context: makeContext())
        #expect(await device.sentTimers == [timer(.monday, 7, 0)])

        // 月曜をオフにすると次は水曜になる
        _ = try await service.setTimer(request: setTimerRequest([protoTimer(.monday, 7, 0, isValid: true)]), context: makeContext())
        #expect(await device.sentTimers == [timer(.monday, 7, 0), timer(.wednesday, 7, 0)])

        // 水曜もオフにすると次のタイマーはなくなる
        _ = try await service.setTimer(request: setTimerRequest([protoTimer(.wednesday, 7, 0, isValid: true)]), context: makeContext())
        #expect(await device.sentTimers == [timer(.monday, 7, 0), timer(.wednesday, 7, 0), nil])
    }

    @Test func setTimerReturnsOKEvenIfDeviceFails() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        let service = makeService(repository: repository, device: UnimplementedDeviceClient())
        let response = try await service.setTimer(request: setTimerRequest([protoTimer(.monday, 7, 0)]), context: makeContext())
        #expect(response.code.code == .ok)
        #expect(try await repository.loadAll() == [timer(.monday, 7, 0)])
    }

    @Test func setTimerReturnsInternalErrorOnDatabaseFailure() async throws {
        let service = makeService(repository: FailingTimerRepository())
        let error = await #expect(throws: RPCError.self) {
            try await service.setTimer(request: setTimerRequest([protoTimer(.monday, 7, 0)]), context: makeContext())
        }
        #expect(error?.code == .internalError)
    }

    // MARK: - GetTimer

    @Test func getTimerReturnsSavedTimers() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        try await repository.save([timer(.friday, 6, 30, isOff: true), timer(.sunday, 9, 0)])
        let response = try await makeService(repository: repository).getTimer(request: Google_Protobuf_Empty(), context: makeContext())
        #expect(response.code.code == .ok)
        #expect(response.timerData == [protoTimer(.sunday, 9, 0), protoTimer(.friday, 6, 30, isValid: true)])
    }

    @Test func getTimerReturnsEmptyWhenNothingSaved() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        let response = try await makeService(repository: repository).getTimer(request: Google_Protobuf_Empty(), context: makeContext())
        #expect(response.code.code == .ok)
        #expect(response.timerData.isEmpty)
    }

    @Test func getTimerReturnsInternalErrorOnDatabaseFailure() async {
        let error = await #expect(throws: RPCError.self) {
            try await makeService(repository: FailingTimerRepository()).getTimer(request: Google_Protobuf_Empty(), context: makeContext())
        }
        #expect(error?.code == .internalError)
    }

    // MARK: - NextTimer

    @Test func nextTimerReturnsNextEnabledTimer() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        try await repository.save([timer(.sunday, 9, 0), timer(.monday, 7, 0, isOff: true), timer(.tuesday, 6, 0)])
        let response = try await makeService(repository: repository).nextTimer(request: Google_Protobuf_Empty(), context: makeContext())
        #expect(response.code.code == .ok)
        #expect(response.hasTimer)
        #expect(response.timer == protoTimer(.tuesday, 6, 0))
    }

    @Test func nextTimerHasNoTimerWhenNoneEnabled() async throws {
        let repository = try SQLiteTimerRepository(path: ":memory:")
        try await repository.save([timer(.monday, 7, 0, isOff: true)])
        let response = try await makeService(repository: repository).nextTimer(request: Google_Protobuf_Empty(), context: makeContext())
        #expect(response.code.code == .ok)
        #expect(!response.hasTimer)
    }

    @Test func nextTimerReturnsInternalErrorOnDatabaseFailure() async {
        let error = await #expect(throws: RPCError.self) {
            try await makeService(repository: FailingTimerRepository()).nextTimer(request: Google_Protobuf_Empty(), context: makeContext())
        }
        #expect(error?.code == .internalError)
    }

    // MARK: - デバイス操作

    @Test func openAndCloseCurtainReturnOKWhenDeviceSucceeds() async throws {
        let device = MockDeviceClient()
        let service = makeService(repository: try SQLiteTimerRepository(path: ":memory:"), device: device)
        let open = try await service.openCurtain(request: Google_Protobuf_Empty(), context: makeContext())
        let close = try await service.closeCurtain(request: Google_Protobuf_Empty(), context: makeContext())
        #expect(open.code.code == .ok)
        #expect(close.code.code == .ok)
        #expect(await device.openCount == 1)
        #expect(await device.closeCount == 1)
    }

    @Test func getBatteryReturnsBatteryWhenDeviceSucceeds() async throws {
        let service = makeService(repository: try SQLiteTimerRepository(path: ":memory:"), device: MockDeviceClient())
        let response = try await service.getBattery(request: Google_Protobuf_Empty(), context: makeContext())
        #expect(response.code.code == .ok)
        #expect(response.hasBattery)
        #expect(response.battery == "80")
    }

    @Test(arguments: [true, false])
    func deviceOperationsReturnDeviceNotActivateOnFailure(useStub: Bool) async throws {
        // 未実装のスタブ・応答のないデバイスのどちらでも ERRORCODE_DEVICENOTACTIVATE を返す
        let device: any DeviceClient = useStub ? UnimplementedDeviceClient() : MockDeviceClient(error: TestError())
        let service = makeService(repository: try SQLiteTimerRepository(path: ":memory:"), device: device)

        let open = try await service.openCurtain(request: Google_Protobuf_Empty(), context: makeContext())
        let close = try await service.closeCurtain(request: Google_Protobuf_Empty(), context: makeContext())
        let battery = try await service.getBattery(request: Google_Protobuf_Empty(), context: makeContext())

        #expect(open.code.code == .devicenotactivate)
        #expect(close.code.code == .devicenotactivate)
        #expect(battery.code.code == .devicenotactivate)
        #expect(!battery.hasBattery)
    }
}
