# Sunrise-Server

Sunrise（カーテン開閉タイマー）のサーバです。Sunrise-Client（iOS アプリ）から gRPC のリクエストを受け付け、曜日ごとのタイマー設定を SQLite に保存します。また、カーテンデバイス（Sunrise-Device）に指示を送ります。

- 動作環境：macOS 15 以降（MacBook M1 Air で動作させる想定）
- クライアントとは Tailscale（VPN）経由で通信します。gRPC 自体は平文（TLS なし）で待ち受けます。

## 必要なもの

- Swift 6 以降（Xcode）
- proto を変更した場合のみ：Homebrew の `protoc`、`protoc-gen-swift`、`protoc-gen-grpc-swift-2`
  ```sh
  brew install protobuf swift-protobuf protoc-gen-grpc-swift
  ```

## ビルドと起動

```sh
swift build -c release
.build/release/SunriseServer
```

起動すると `Sunrise-Server listening on [ipv4]0.0.0.0:50051` と表示されます。

### 環境変数

| 変数 | 既定値 | 内容 |
|---|---|---|
| `SUNRISE_HOST` | `0.0.0.0` | 待ち受ける IPv4 アドレス。Tailscale からの接続だけに限定する場合は、この PC の Tailscale のアドレス（100.x.x.x）を指定する |
| `SUNRISE_PORT` | `50051` | 待ち受けるポート番号（1〜65535） |
| `SUNRISE_DB_PATH` | `~/Library/Application Support/Sunrise-Server/sunrise.sqlite3` | SQLite ファイルのパス |

## proto からのコード生成

`../proto/` を変更した場合は、以下を実行してから再ビルドしてください。

```sh
./scripts/generate-protos.sh
```

`../proto/common/` と `../proto/server-client/` を `Protos/` に同期し（書き込み権限は外します）、`Sources/SunriseServerCore/Generated/` にサーバ用の Swift コードを生成します。`Generated/` 以下は直接編集しないでください。

## テスト

```sh
swift test
```

## RPC の仕様

| RPC | 処理 |
|---|---|
| SetTimer | タイマー設定を検証して保存する。不正な値（曜日が未指定、時刻が範囲外、曜日の重複）の場合は gRPC の `INVALID_ARGUMENT` を返し、何も保存しない。次のタイマーが変わった場合はデバイスへ送信する |
| GetTimer | 保存されているタイマー設定を日曜〜土曜の順に返す（未設定の曜日は含めない） |
| NextTimer | 現在時刻より後で最も早く動作するタイマーを返す（オフの曜日は除く）。ない場合は `timer` を設定しない |
| OpenCurtain / CloseCurtain / GetBattery | デバイスに指示を送る。デバイスから応答がない場合は `ERRORCODE_DEVICENOTACTIVATE` を返す |

- `SingleTimer.isValid` は、クライアントと同じく「true のとき、その曜日のタイマーをオフにする」という意味で扱います。
- DB の処理に失敗した場合は gRPC の `INTERNAL` を返します。

## 未実装の機能

- デバイス（Sunrise-Device）との通信。`server-device.proto` が決まっていないため、現在は `UnimplementedDeviceClient` を使っています。そのため OpenCurtain、CloseCurtain、GetBattery は常に `ERRORCODE_DEVICENOTACTIVATE` を返します。
- カーテンがすでに開いている（閉じている）場合のエラー。`error.proto` にエラーコードを追加する必要があるため保留しています。
