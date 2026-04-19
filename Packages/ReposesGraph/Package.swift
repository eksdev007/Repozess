// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ReposesGraph",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesSemanticGraphModel",
            targets: ["ReposesSemanticGraphModel"]
        ),
        .library(
            name: "ReposesGraphProjection",
            targets: ["ReposesGraphProjection"]
        ),
        .library(
            name: "ReposesWorkspaceGraph",
            targets: ["ReposesWorkspaceGraph"]
        ),
    ],
    dependencies: [
        .package(path: "../ReposesCore"),
        .package(path: "../ReposesIndexing"),
    ],
    targets: [
        .target(
            name: "ReposesSemanticGraphModel",
            dependencies: [
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
            ],
            path: "Sources/SemanticGraphModel"
        ),
        .target(
            name: "ReposesGraphProjection",
            dependencies: [
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
                "ReposesSemanticGraphModel",
            ],
            path: "Sources/GraphProjection"
        ),
        .target(
            name: "ReposesWorkspaceGraph",
            dependencies: [
                .product(name: "ReposesWorkspaceModel", package: "ReposesCore"),
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
                .product(name: "ReposesRepositoryScanning", package: "ReposesIndexing"),
                .product(name: "ReposesSwiftSyntaxIndexing", package: "ReposesIndexing"),
                "ReposesSemanticGraphModel",
                "ReposesGraphProjection",
            ],
            path: "Sources/WorkspaceGraph"
        ),
        .testTarget(
            name: "ReposesGraphTests",
            dependencies: [
                "ReposesSemanticGraphModel",
                "ReposesGraphProjection",
                "ReposesWorkspaceGraph",
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
                .product(name: "ReposesRepositoryScanning", package: "ReposesIndexing"),
                .product(name: "ReposesSwiftSyntaxIndexing", package: "ReposesIndexing"),
            ],
            path: "Tests/ReposesGraphTests"
        ),
    ]
)
