// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Sunrise-Server",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "SunriseServer", targets: ["SunriseServer"]),
    ],
    dependencies: [
        // クライアント（Sunrise-Client）と同じ gRPC 関連パッケージを使用する
        .package(url: "https://github.com/grpc/grpc-swift-2.git", from: "2.4.4"),
        .package(url: "https://github.com/grpc/grpc-swift-nio-transport.git", from: "2.13.3"),
        .package(url: "https://github.com/grpc/grpc-swift-protobuf.git", from: "2.5.0"),
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.43.0"),
    ],
    targets: [
        // 起動処理のみ
        .executableTarget(
            name: "SunriseServer",
            dependencies: ["SunriseServerCore"]
        ),
        // サービス実装・DB・ドメインロジック（テスト対象）
        .target(
            name: "SunriseServerCore",
            dependencies: [
                .product(name: "GRPCCore", package: "grpc-swift-2"),
                .product(name: "GRPCNIOTransportHTTP2", package: "grpc-swift-nio-transport"),
                .product(name: "GRPCProtobuf", package: "grpc-swift-protobuf"),
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
            ],
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        .testTarget(
            name: "SunriseServerCoreTests",
            dependencies: ["SunriseServerCore"]
        ),
    ]
)
