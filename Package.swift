// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MacMixer",
    platforms: [
        .macOS("14.2")
    ],
    products: [
        .executable(
            name: "MacMixer",
            targets: ["MacMixer"]
        )
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "MacMixer",
            dependencies: [],
            path: "Sources/MacMixer",
            linkerSettings: [
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI")
            ]
        )
    ]
)
