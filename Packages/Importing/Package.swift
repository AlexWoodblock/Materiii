// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "Importing",
    platforms: [
        .macOS(.v15),
        .iOS(.v17),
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
    ],
    targets: [
        .target(
            name: "Importing",
            dependencies: [
                .product(name: "Core", package: "Core"),
                .product(name: "MetadataDB", package: "MetadataDB"),
            ],
            resources: [.process("Localizable.xcstrings")]
        ),
    ]
)
