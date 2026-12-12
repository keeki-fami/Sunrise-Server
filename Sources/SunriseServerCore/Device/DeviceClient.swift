//
//  DeviceClient.swift
//  SunriseServerCore
//
//  カーテンデバイス（Sunrise-Device）との通信。
//  デバイスへの gRPC の通信内容は未決定のため、現時点では未実装のスタブのみを用意する。
//  デバイスからサーバへリクエストが来ることはなく、クライアントからの RPC の処理中にサーバからデバイスを呼び出す。
//

import Foundation

/// デバイスとの通信で発生するエラー
enum DeviceError: Error, Equatable {
    /// デバイスとの通信が未実装
    case notImplemented
    /// デバイスから応答がない
    case notResponding
}

/// デバイスに対して行う操作。テストでモックに差し替えられるよう protocol にしている。
protocol DeviceClient: Sendable {
    /// カーテンを開く
    func openCurtain() async throws
    /// カーテンを閉じる
    func closeCurtain() async throws
    /// バッテリー残量を取得する
    func getBattery() async throws -> String
    /// 次に動作するタイマーをデバイスに送信する。動作するタイマーがない場合は nil。
    func sendNextTimer(_ timer: DayTimer?) async throws
}

/// デバイスとの通信が決まるまで使用するスタブ。すべての操作で `DeviceError.notImplemented` を投げる。
struct UnimplementedDeviceClient: DeviceClient {
    init() {}

    func openCurtain() async throws {
        // TODO: server-device.proto が決まり次第、デバイスへカーテンを開く RPC を送る
        // TODO: カーテンがすでに開いている場合のエラーを返す（error.proto にエラーコードを追加する必要があるため保留）
        throw DeviceError.notImplemented
    }

    func closeCurtain() async throws {
        // TODO: server-device.proto が決まり次第、デバイスへカーテンを閉じる RPC を送る
        // TODO: カーテンがすでに閉じている場合のエラーを返す（error.proto にエラーコードを追加する必要があるため保留）
        throw DeviceError.notImplemented
    }

    func getBattery() async throws -> String {
        // TODO: server-device.proto が決まり次第、デバイスへバッテリー残量を問い合わせる
        throw DeviceError.notImplemented
    }

    func sendNextTimer(_ timer: DayTimer?) async throws {
        // TODO: server-device.proto が決まり次第、次のタイマー時刻をデバイスへ送信する
        throw DeviceError.notImplemented
    }
}
