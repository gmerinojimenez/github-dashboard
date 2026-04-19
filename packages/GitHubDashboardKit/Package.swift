// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "GitHubDashboardKit",
    platforms: [
        .macOS(.v14),
        .iOS(.v17)
    ],
    products: [
        .library(name: "GitHubDashboardKit", targets: ["GitHubDashboardKit"]),
    ],
    targets: [
        .target(
            name: "GitHubDashboardKit",
            path: "Sources/GitHubDashboardKit"
        ),
        .testTarget(
            name: "GitHubDashboardKitTests",
            dependencies: ["GitHubDashboardKit"],
            path: "Tests/GitHubDashboardKitTests"
        ),
    ]
)
