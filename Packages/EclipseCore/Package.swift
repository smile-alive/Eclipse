// swift-tools-version: 6.4
import PackageDescription

/// Swift 7 起默认开启的检查。
let swiftSettings: [SwiftSetting] = [
    "ExistentialAny", "ImmutableWeakCaptures", "InferIsolatedConformances", "InternalImportsByDefault",
    "MemberImportVisibility", "NonisolatedNonsendingByDefault",
].map { .enableUpcomingFeature($0) }

let package = Package(
    name: "EclipseCore",
    platforms: [.macOS(.v27)],
    products: [
        .library(name: "EclipseCore", targets: ["EclipseCore"])
    ],
    targets: [
        .target(name: "EclipseCore", swiftSettings: swiftSettings),
        .testTarget(
            name: "EclipseCoreTests",
            dependencies: ["EclipseCore"],
            swiftSettings: swiftSettings
        ),
    ]
)
