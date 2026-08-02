// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "MetadataDB",
    platforms: [
        .macOS(.v15),
        .iOS(.v17),
    ],
    products: [
        .library(
            name: "MetadataDB",
            targets: ["MetadataDB"]
        ),
    ],
    dependencies: [
        .package(path: "../Core"),
    ],
    targets: [
        .target(
            name: "MetadataDB",
            dependencies: [
                .product(name: "Core", package: "Core"),
            ]
        ),
    ]
)
