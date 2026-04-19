// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ReposesCore",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "ReposesGeometry",
            targets: ["ReposesGeometry"]
        ),
        .library(
            name: "ReposesWorkspaceModel",
            targets: ["ReposesWorkspaceModel"]
        ),
    ],
    targets: [
        .target(
            name: "ReposesGeometry",
            path: "Sources/Geometry"
        ),
        .target(
            name: "ReposesWorkspaceModel",
            path: "Sources/WorkspaceModel"
        ),
        .testTarget(
            name: "ReposesCoreTests",
            dependencies: [
                "ReposesGeometry",
                "ReposesWorkspaceModel",
            ],
            path: "Tests/ReposesCoreTests"
        ),
    ]
)
