// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "Reposes",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .executable(
            name: "Reposes",
            targets: ["Reposes"]
        ),
        .executable(
            name: "app",
            targets: ["AppLauncher"]
        ),
    ],
    dependencies: [
        .package(path: "Packages/ReposesCore"),
        .package(path: "Packages/ReposesIndexing"),
        .package(path: "Packages/ReposesGraph"),
        .package(path: "Packages/ReposesScene"),
        .package(path: "Packages/ReposesCanvasEngine"),
        .package(path: "Packages/ReposesShell"),
    ],
    targets: [
        .executableTarget(
            name: "Reposes",
            dependencies: [
                .product(name: "ReposesShellApp", package: "ReposesShell"),
            ],
            path: "Sources/App"
        ),
        .executableTarget(
            name: "AppLauncher",
            path: "Sources/Launcher"
        ),
        .testTarget(
            name: "ReposesTests",
            dependencies: [
                "AppLauncher",
                .product(name: "ReposesGeometry", package: "ReposesCore"),
                .product(name: "ReposesWorkspaceModel", package: "ReposesCore"),
                .product(name: "ReposesRepositoryModel", package: "ReposesIndexing"),
                .product(name: "ReposesRepositoryScanning", package: "ReposesIndexing"),
                .product(name: "ReposesSwiftSyntaxIndexing", package: "ReposesIndexing"),
                .product(name: "ReposesSemanticGraphModel", package: "ReposesGraph"),
                .product(name: "ReposesWorkspaceGraph", package: "ReposesGraph"),
                .product(name: "ReposesScene", package: "ReposesScene"),
                .product(name: "ReposesCanvasModel", package: "ReposesCanvasEngine"),
                .product(name: "ReposesCanvasRendering", package: "ReposesCanvasEngine"),
                .product(name: "ReposesShellSupport", package: "ReposesShell"),
                .product(name: "ReposesWorkspaceFeature", package: "ReposesShell"),
                .product(name: "ReposesWorkspaceUI", package: "ReposesShell"),
            ],
            path: "Tests/ReposesTests"
        ),
    ]
)
