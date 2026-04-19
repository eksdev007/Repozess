// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "RepoSessUI",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesSemanticStyle",
            targets: ["ReposesSemanticStyle"]
        ),
        .library(
            name: "ReposesInspectorUI",
            targets: ["ReposesInspectorUI"]
        ),
    ],
    dependencies: [
        .package(path: "../ReposesGraph"),
    ],
    targets: [
        .target(
            name: "ReposesSemanticStyle",
            dependencies: [
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
            ],
            path: "Sources/SemanticStyle"
        ),
        .target(
            name: "ReposesInspectorUI",
            dependencies: [
                "ReposesSemanticStyle",
            ],
            path: "Sources/InspectorUI"
        ),
        .testTarget(
            name: "RepoSessUITests",
            dependencies: [
                "ReposesSemanticStyle",
            ],
            path: "Tests/RepoSessUITests"
        ),
    ]
)
