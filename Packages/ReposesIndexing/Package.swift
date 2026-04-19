// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ReposesIndexing",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesRepositoryModel",
            targets: ["ReposesRepositoryModel"]
        ),
        .library(
            name: "ReposesRepositoryScanning",
            targets: ["ReposesRepositoryScanning"]
        ),
        .library(
            name: "ReposesSwiftSyntaxIndexing",
            targets: ["ReposesSwiftSyntaxIndexing"]
        ),
    ],
    dependencies: [
        .package(path: "../ReposesCore"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "602.0.0"),
    ],
    targets: [
        .target(
            name: "ReposesRepositoryModel",
            path: "Sources/RepositoryModel"
        ),
        .target(
            name: "ReposesRepositoryScanning",
            dependencies: [
                .product(name: "ReposesWorkspaceModel", package: "ReposesCore"),
                "ReposesRepositoryModel",
            ],
            path: "Sources/RepositoryScanning"
        ),
        .target(
            name: "ReposesSwiftSyntaxIndexing",
            dependencies: [
                .product(name: "ReposesWorkspaceModel", package: "ReposesCore"),
                "ReposesRepositoryModel",
                "ReposesRepositoryScanning",
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ],
            path: "Sources/SwiftSyntaxIndexing"
        ),
        .testTarget(
            name: "ReposesIndexingTests",
            dependencies: [
                "ReposesRepositoryModel",
                "ReposesRepositoryScanning",
                "ReposesSwiftSyntaxIndexing",
            ],
            path: "Tests/ReposesIndexingTests"
        ),
    ]
)
