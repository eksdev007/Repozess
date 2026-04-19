// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ReposesCanvasEngine",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesCanvasModel",
            targets: ["ReposesCanvasModel"]
        ),
        .library(
            name: "ReposesCanvasRendering",
            targets: ["ReposesCanvasRendering"]
        ),
    ],
    dependencies: [
        .package(path: "../ReposesCore"),
        .package(path: "../ReposesGraph"),
        .package(path: "../ReposesScene"),
        .package(path: "../RepoSessUI"),
    ],
    targets: [
        .target(
            name: "ReposesCanvasModel",
            dependencies: [
                .product(name: "ReposesGeometry", package: "ReposesCore"),
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesScene", package: "ReposesScene"),
                .product(name: "ReposesSemanticStyle", package: "RepoSessUI"),
            ],
            path: "Sources/CanvasModel"
        ),
        .target(
            name: "ReposesCanvasRendering",
            dependencies: [
                .product(name: "ReposesGeometry", package: "ReposesCore"),
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                "ReposesCanvasModel",
                .product(name: "ReposesScene", package: "ReposesScene"),
                .product(name: "ReposesSemanticStyle", package: "RepoSessUI"),
            ],
            path: "Sources/CanvasRendering"
        ),
        .testTarget(
            name: "ReposesCanvasEngineTests",
            dependencies: [
                "ReposesCanvasModel",
                "ReposesCanvasRendering",
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesScene", package: "ReposesScene"),
            ],
            path: "Tests/ReposesCanvasEngineTests"
        ),
    ]
)
