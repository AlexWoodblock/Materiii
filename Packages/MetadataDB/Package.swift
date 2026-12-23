// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "MetadataDB",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v15),
        .iOS(.v26),
    ],
    products: [
        .library(
            name: "MetadataDB",
            targets: ["MetadataDB"]
        ),
    ],
    dependencies: [
        .package(path: "../Core"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.5.4"),
    ],
    targets: [
        .target(
            name: "MetadataDB",
            dependencies: [
                .product(name: "Core", package: "Core"),
                .product(name: "Logging", package: "swift-log"),
            ],
            resources: [.process("Localizable.xcstrings")]
        ),
    ]
)
