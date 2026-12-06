// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "PeriodicBench",
    platforms: [.iOS(.v18), .macOS(.v15)],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(
            name: "PeriodicBench",
            dependencies: [.product(name: "Periodic", package: "swiftui-periodic")]
        ),
    ]
)
