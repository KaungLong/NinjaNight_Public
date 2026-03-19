// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NinjaNightDomain",
    platforms: [.iOS(.v16), .macOS(.v12)],
    products: [
        .library(name: "NinjaNightDomain", targets: ["NinjaNightDomain"]),
    ],
    targets: [
        .target(
            name: "NinjaNightDomain",
            path: "Sources/NinjaNightDomain"
        ),
        .testTarget(
            name: "NinjaNightDomainTests",
            dependencies: ["NinjaNightDomain"],
            path: "Tests/NinjaNightDomainTests"
        ),
    ]
)
