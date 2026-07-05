// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VoiceCommitWidget",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "VoiceCommitWidget",
            targets: ["VoiceCommitWidget"]
        )
    ],
    targets: [
        .target(
            name: "VoiceCommitWidget"
        ),
        .testTarget(
            name: "VoiceCommitWidgetTests",
            dependencies: ["VoiceCommitWidget"]
        )
    ]
)
