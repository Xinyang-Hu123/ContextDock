// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "ContextDock",
    platforms: [
        .macOS(.v15),
    ],
    products: [
        .executable(
            name: "ContextDock",
            targets: ["ContextDock"]
        ),
    ],
    targets: [
        .executableTarget(
            name: "ContextDock"
        ),
        .testTarget(
            name: "ContextDockTests",
            dependencies: ["ContextDock"]
        ),
        .testTarget(
            name: "ContextDockUITests",
            dependencies: ["ContextDock"]
        ),
    ]
)
