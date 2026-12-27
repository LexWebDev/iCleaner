// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "iCleanerCore",
    platforms: [.macOS("27.0")],
    products: [
        .library(name: "iCleanerCore", targets: ["iCleanerCore"]),
        .executable(name: "icleaner-dryrun", targets: ["DryRun"]),
    ],
    targets: [
        .target(name: "iCleanerCore"),
        .executableTarget(name: "DryRun", dependencies: ["iCleanerCore"]),
        .testTarget(name: "iCleanerCoreTests", dependencies: ["iCleanerCore"]),
    ],
    swiftLanguageModes: [.v6]
)
