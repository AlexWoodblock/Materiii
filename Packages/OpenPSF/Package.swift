// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "OpenPSF",
    platforms: [
        .macOS(.v15),
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "COpenPSF",
            targets: ["COpenPSF"]
        ),
    ],
    targets: [
        .target(
            name: "COpenPSF",
            path: "Sources/COpenPSF",
            exclude: [
                "highly_experimental/src/r3000dis.c",
                "highly_experimental/src/r3000dis.h",
            ],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("include"),
                .headerSearchPath("src"),
                .headerSearchPath("src/akao"),
                .headerSearchPath("psflib/include"),
                .headerSearchPath("highly_experimental/include"),
                .headerSearchPath("generated"),
                .define("NDEBUG"),
                .define("_LIB"),
                .define("EMU_COMPILE"),
                .define("EMU_LITTLE_ENDIAN"),
                .define("OPENPSF_EMBED_OPENBIOS"),
                .unsafeFlags(["-fwrapv", "-w"]),
            ],
            cxxSettings: [
                .headerSearchPath("include"),
                .headerSearchPath("src"),
                .headerSearchPath("src/akao"),
                .headerSearchPath("psflib/include"),
                .headerSearchPath("highly_experimental/include"),
                .headerSearchPath("generated"),
                .define("NDEBUG"),
                .define("_LIB"),
                .define("EMU_COMPILE"),
                .define("EMU_LITTLE_ENDIAN"),
                .define("OPENPSF_EMBED_OPENBIOS"),
                .unsafeFlags(["-fwrapv", "-w"]),
            ],
            linkerSettings: [
                .linkedLibrary("z"),
                .linkedLibrary("c++"),
            ]
        ),
    ],
    cxxLanguageStandard: .cxx17
)
