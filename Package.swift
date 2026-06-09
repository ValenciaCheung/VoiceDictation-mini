// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoiceDictation",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/WhisperKit", from: "0.9.0")
    ],
    targets: [
        .executableTarget(
            name: "VoiceDictation",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit")
            ],
            linkerSettings: [
                // Carbon is required for the global hotkey API (RegisterEventHotKey),
                // which is not exposed through the Swift overlays.
                .linkedFramework("Carbon")
            ]
        )
    ],
    // Tools-version is 6.0, but we build in the Swift 5 language mode so the
    // actor / @MainActor design compiles without fighting strict-concurrency
    // checks on the many C-callback and real-time-audio boundaries.
    swiftLanguageModes: [.v5]
)
