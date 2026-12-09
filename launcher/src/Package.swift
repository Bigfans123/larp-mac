// swift-tools-version:5.9
// Derived from virtual-67/Virtual (LGPL-2.1-or-later, Copyright © 2026 Daniel Özdek)
// Adapted for Larp Mac Launcher on Apple Silicon UMA / Metal.
import PackageDescription

let package = Package(
    name: "LarpMacLauncher",
    platforms: [.macOS(.v13)],
    products: [
        .library(name: "LarpLauncherCore", targets: ["LarpLauncherCore"]),
        .executable(name: "LarpMacLauncher", targets: ["LarpMacLauncher"]),
        .executable(name: "LarpLauncherTests", targets: ["LarpLauncherTests"]),
    ],
    targets: [
        .target(
            name: "LarpLauncherCore",
            path: "Sources/LarpLauncherCore"
        ),
        .executableTarget(
            name: "LarpMacLauncher",
            dependencies: ["LarpLauncherCore"],
            path: "Sources/LarpMacLauncher"
        ),
        .executableTarget(
            name: "LarpLauncherTests",
            dependencies: ["LarpLauncherCore"],
            path: "Sources/LarpLauncherTests"
        ),
    ]
)
