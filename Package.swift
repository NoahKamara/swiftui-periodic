// swift-tools-version: 6.4
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "swiftui-periodic",
    platforms: [
        .iOS(.v18),
        .macOS(.v15),
        .visionOS(.v2),
    ],
    products: [
        .library(
            name: "Periodic",
            targets: ["Periodic"]
        ),
    ],
    targets: [
        .target(
            name: "Periodic",
            swiftSettings: [
                .enableUpcomingFeature("ApproachableConcurrency"),
            ],
        ),
        .testTarget(
            name: "PeriodicTests",
            dependencies: ["Periodic"],
        ),
    ]
)
