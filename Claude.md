# CLAUDE.md
このファイルはSunriseプロジェクトのうち、「Sunrise-Server」に関するものです。
Sunrise-Serverに関する作業をする前に必ず本ファイルを確認してください。

---

# 1. Sunrise-Serverの概要
- プロジェクト名：Sunrise-Server

## 概要
- このプログラムは、MacBook M1 Air上で、動作する予定である。
- このプログラムは、TalescaleによってVPNで接続されているモバイルアプリからリクエストを受け付ける。
 
#### 目的
- Sunrise-Serverにリクエストを行い、タイマーの設定、開閉の指示、デバイスのバッテリー残量などを問い合わせる。

## 主な機能
- 以下のクライアントからのリクエストについて、デバイスにリクエストを要求したりする。以下のものは一部である。
   - 曜日ごとのタイマー情報の保存を行い、次のタイマー時刻に変更があればデバイスに送信する
   - デバイスのバッテリー残量を要求されたら、デバイスに問い合わせる。
- SQLiteを用いてデータの管理を行う。

## 対象ユーザー
- 自分

---

# 2. 技術スタック

本プロジェクトでは以下の技術を使用します。

- 言語
	- Swift
- フレームワーク
	- grpc-swift2 : gRPC用フレームワーク
- テスト：Swift Testing
- 実行環境
	- サーバとの通信について
		- このアプリが通信を行うサーバは、「Talescale」というアプリによってVPN接続されているPCで動作する。
		- サーバとの通信は、gRPCによって行う。protoファイルは、プロジェクトのルートに、`proto`ディレクトリが存在し、そこに存在する。

既存の技術構成を尊重し、明示的な指示がない限り、新しい技術やライブラリを勝手に導入しないでください。

---
# 3. クライアントからの要求

クライアントからの要求は、gRPCで実装される。/Sunrise-Clientの`# 3. サーバと行う通信一覧`を参照する。


# 4. 実装するエラー

/Sunrise-Clientの`# 4. 実装するエラー`を参照する。

# 5. ビルド時
本プロジェクトは Swift Package Manager（SPM）で構成する（Xcode プロジェクトは使用しない）。
SwiftProtobufプラグインを用いて、protoファイルからswiftコードを生成する。
protoファイルはSunrise-Server外に存在するため、以下のような形式で、使用するprotoファイルを rsync で `Protos/` に同期する。
```
rsync -au --include="*/" --include="*.proto" --exclude="*" "/プロジェクト外のパス/" "Protos/"
```
Sunrise-Server下に同期したprotoファイルは、すべてwrite権限は与えられていない設定とする。
また、使用するprotoファイルは、以下の通りである。
- common/ 以下の全てのprotoファイル
- server-client/ 以下の全てのprotoファイル
- （デバイスとの通信内容が決まり次第、server-device/ 以下の全てのprotoファイルを追加する）

実装は、シェルスクリプト `scripts/generate-protos.sh` で行う。protoファイルを変更した場合は、`swift build` の前に実行する。
- `../proto/` の上記ファイルを `Protos/` にrsyncで同期し、同期したprotoファイルの書き込み権限を外す。
- Homebrewの `protoc`、`protoc-gen-swift`、`protoc-gen-grpc-swift-2` で、`Sources/SunriseServerCore/Generated/` にSwiftコードを生成する（サーバ用のコードのみ）。
- `Sources/SunriseServerCore/Generated/` 以下は自動生成のため、直接編集しない。

ディレクトリ構成は以下の通りとする。
```
Sunrise-Server/
├── Package.swift
├── Protos/                    // ../proto から同期（編集しない）
├── scripts/generate-protos.sh
├── Sources/
│   ├── SunriseServer/         // エントリポイント（main.swift）
│   └── SunriseServerCore/
│       ├── App/               // 設定の読み込み・サーバの起動
│       ├── Service/           // クライアントからの RPC の実装
│       ├── Database/          // SQLite によるタイマー設定の保存
│       ├── Domain/            // タイマーの型・次のタイマーの計算
│       ├── Device/            // デバイスとの通信（未実装のスタブ）
│       └── Generated/         // 自動生成（編集しない）
└── Tests/SunriseServerCoreTests/
```

# 6. デバイスとの通信について

デバイスへのgRPCによる通信内容は、現時点では決定していない。コメントアウトで今後実装することを記述しておく。
なお、デバイスからリクエストが飛ぶことはなく、クライアントからのgRPCによる手続きの中に、デバイスへのスタブ呼び出し処理を行う予定である。

# 7. その他

その他についてのルールは、全体のプロジェクトのルートにあるCLAUDE.mdを参照して下さい。