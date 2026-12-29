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
                "CLibgme",
            ],
            resources: [.process("Localizable.xcstrings")],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Accelerate"),
                .linkedFramework("MediaPlayer", .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS])),
            ]
        ),
        .target(
            name: "CLibgme",
            exclude: [
                "README.md",
                "gme/ext/LICENSE",
            ],
            sources: ["CGME.c", "gme"],
            publicHeadersPath: "include/gme",
            cSettings: [
                .unsafeFlags(["-w"]),
            ],
            cxxSettings: [
                .headerSearchPath("gme"),
                .define("BLARGG_LITTLE_ENDIAN", .when(platforms: [.macOS, .iOS, .tvOS, .visionOS, .watchOS])),
                .define("VGM_YM2612_NUKED"),
                .unsafeFlags(["-w"]),
            ],
            linkerSettings: [
                .linkedLibrary("z"),
            ]
        ),
    ]
)
