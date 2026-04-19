// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ReposesScene",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesScene",
            targets: ["ReposesScene"]
        ),
    ],
    dependencies: [
        .package(path: "../ReposesGraph"),
    ],
    targets: [
        .target(
            name: "ReposesScene",
            dependencies: [
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesGraphProjection", package: "ReposesGraph"),
            ],
            path: "Sources/SceneComposition"
        ),
        .testTarget(
            name: "ReposesSceneTests",
            dependencies: [
                "ReposesScene",
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesGraphProjection", package: "ReposesGraph"),
            ],
            path: "Tests/ReposesSceneTests"
        ),
    ]
)
