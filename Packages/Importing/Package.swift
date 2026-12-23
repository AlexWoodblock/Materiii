// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Importing",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "Importing",
            targets: ["Importing"]
        ),
    ],
    dependencies: [
        .package(path: "../Core"),
        .package(path: "../MetadataDB"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.4"),
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", from: "0.9.19"),
    ],
    targets: [
        .target(
            name: "Importing",
            dependencies: [
                .product(name: "Core", package: "Core"),
                .product(name: "MetadataDB", package: "MetadataDB"),
                .product(name: "Logging", package: "swift-log"),
                .product(name: "ZIPFoundation", package: "ZIPFoundation"),
            ],
            resources: [.process("Localizable.xcstrings")]
        ),
    ]
)
