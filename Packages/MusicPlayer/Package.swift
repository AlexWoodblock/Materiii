// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MusicPlayer",
    platforms: [
        .macOS(.v15),
        .iOS(.v17)
    ],
    products: [
        .library(
            name: "MusicPlayer",
            targets: ["MusicPlayer"]
        )
    ],
    dependencies: [
        .package(path: "../Core")
    ],
    targets: [
        .target(
            name: "MusicPlayer",
            dependencies: [
                .product(name: "Core", package: "Core"),
                "CLibgme"
            ],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Accelerate"),
                .linkedFramework("MediaPlayer", .when(platforms: [.macOS, .iOS, .tvOS, .watchOS, .visionOS]))
            ]
        ),
        .target(
            name: "CLibgme",
            exclude: [
                "gme/ext/LICENSE",
                "gme/ext/CHANGELOG.md",
                "gme/ext/README.md"
            ],
            sources: ["CGME.c", "gme"],
            publicHeadersPath: "include/gme",
            cxxSettings: [
                .headerSearchPath("gme"),
                .define("BLARGG_LITTLE_ENDIAN", .when(platforms: [.macOS, .iOS, .tvOS, .visionOS, .watchOS])),
                .define("VGM_YM2612_NUKED")
            ]
        )
    ]
)
