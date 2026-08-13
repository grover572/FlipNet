// swift-tools-version: 5.8

import PackageDescription

let package = Package(
    name: "FlipNet",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "FlipNet", targets: ["ProxyTab"])
    ],
    targets: [
        .executableTarget(
            name: "ProxyTab",
            path: "Sources/ProxyTab"
        )
    ]
)
