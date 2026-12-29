// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "MusicPlayer",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "MusicPlayer",
            targets: ["MusicPlayer"]
        ),
    ],
    dependencies: [
        .package(path: "../Core"),
        .package(path: "../Libgme"),
        .package(path: "../OpenPSF"),
        .package(url: "https://github.com/apple/swift-atomics.git", from: "1.2.0"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.4"),
    ],
    targets: [
        .target(
            name: "MusicPlayer",
            dependencies: [
                .product(name: "Core", package: "Core"),
                .product(name: "Atomics", package: "swift-atomics"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "COpenPSF", package: "OpenPSF"),
                .product(name: "CLibgme", package: "Libgme"),
            ],
            resources: [.process("Localizable.xcstrings")],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Accelerate"),
                .linkedFramework("MediaPlayer", .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS])),
            ]
        ),
    ]
)
