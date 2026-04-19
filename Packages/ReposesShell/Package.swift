// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ReposesShell",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesShellApp",
            targets: ["ReposesShellApp"]
        ),
        .library(
            name: "ReposesWorkspaceFeature",
            targets: ["ReposesWorkspaceFeature"]
        ),
        .library(
            name: "ReposesWorkspaceUI",
            targets: ["ReposesWorkspaceUI"]
        ),
        .library(
            name: "ReposesExportFeature",
            targets: ["ReposesExportFeature"]
        ),
        .library(
            name: "ReposesShellSupport",
            targets: ["ReposesShellSupport"]
        ),
    ],
    dependencies: [
        .package(path: "../ReposesCore"),
        .package(path: "../ReposesIndexing"),
        .package(path: "../ReposesGraph"),
        .package(path: "../ReposesScene"),
        .package(path: "../ReposesCanvasEngine"),
        .package(path: "../RepoSessUI"),
    ],
    targets: [
        .target(
            name: "ReposesShellSupport",
            dependencies: [
                .product(name: "ReposesGeometry", package: "ReposesCore"),
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
            ],
            path: "Sources/ShellSupport"
        ),
        .target(
            name: "ReposesWorkspaceFeature",
            dependencies: [
                "ReposesShellSupport",
                .product(name: "ReposesGeometry", package: "ReposesCore"),
                .product(name: "ReposesWorkspaceModel", package: "ReposesCore"),
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesGraphProjection", package: "ReposesGraph"),
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
                .product(name: "ReposesRepositoryScanning", package: "ReposesIndexing"),
                .product(name: "ReposesSwiftSyntaxIndexing", package: "ReposesIndexing"),
                .product(name: "ReposesScene", package: "ReposesScene"),
                .product(name: "ReposesSemanticStyle", package: "RepoSessUI"),
            ],
            path: "Sources/WorkspaceFeature"
        ),
        .target(
            name: "ReposesWorkspaceUI",
            dependencies: [
                "ReposesShellSupport",
                "ReposesWorkspaceFeature",
                "ReposesExportFeature",
                .product(name: "ReposesGeometry", package: "ReposesCore"),
                .product(name: "ReposesWorkspaceModel", package: "ReposesCore"),
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesCanvasRendering", package: "ReposesCanvasEngine"),
                .product(name: "ReposesScene", package: "ReposesScene"),
                .product(name: "ReposesInspectorUI", package: "RepoSessUI"),
                .product(name: "ReposesSemanticStyle", package: "RepoSessUI"),
            ],
            path: "Sources/WorkspaceUI"
        ),
        .target(
            name: "ReposesExportFeature",
            dependencies: [
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesCanvasRendering", package: "ReposesCanvasEngine"),
                .product(name: "ReposesSemanticStyle", package: "RepoSessUI"),
            ],
            path: "Sources/ExportFeature"
        ),
        .target(
            name: "ReposesShellApp",
            dependencies: [
                "ReposesShellSupport",
                "ReposesWorkspaceFeature",
                "ReposesWorkspaceUI",
                "ReposesExportFeature",
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
            ],
            path: "Sources/ShellApp"
        ),
        .testTarget(
            name: "ReposesShellTests",
            dependencies: [
                "ReposesShellSupport",
                "ReposesWorkspaceFeature",
                "ReposesWorkspaceUI",
                "ReposesExportFeature",
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
            ],
            path: "Tests/ReposesShellTests"
        ),
    ]
)
