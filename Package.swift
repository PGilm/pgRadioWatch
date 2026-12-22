// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "pgRadioWatch",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "pgRadioWatch"
        ),
        .testTarget(
            name: "pgRadioWatchTests",
            dependencies: ["pgRadioWatch"]
        )
    ]
)
