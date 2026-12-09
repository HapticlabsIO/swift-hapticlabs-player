// swift-tools-version:5.9

import PackageDescription

/// The engine that plays what .ahap files decode to. `HAPTICS_ENGINE_DIR` builds against a checkout
/// of swift-haptics-engine instead of the release, for engine changes not released yet
let hapticsEngine: Package.Dependency = Context.environment["HAPTICS_ENGINE_DIR"].map { .package(name: "swift-haptics-engine", path: $0) }
    ?? .package(url: "https://github.com/HapticlabsIO/swift-haptics-engine.git", from: "0.1.0")

let package = Package(
    name: "HapticlabsPlayer",
    // macOS, so that the tests run with `swift test`
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "HapticlabsPlayer", targets: ["HapticlabsPlayer"]),
    ],
    dependencies: [hapticsEngine],
    targets: [
        .target(
            name: "HapticlabsPlayer",
            dependencies: [.product(name: "HapticsEngine", package: "swift-haptics-engine")]
        ),
        .testTarget(
            name: "HapticlabsPlayerTests",
            dependencies: ["HapticlabsPlayer"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
