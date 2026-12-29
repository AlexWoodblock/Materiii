// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Libgme",
    platforms: [
        .macOS(.v15),
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "CLibgme",
            targets: ["CLibgme"]
        ),
    ],
    targets: [
        .target(
            name: "CLibgme",
            exclude: [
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
