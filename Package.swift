// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Neblii",
    platforms: [
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "NebliiDesignSystem",
            targets: ["NebliiDesignSystem"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", from: "2.31.3")
    ],
    targets: [
        .target(
            name: "NebliiDesignSystem",
            path: "NebliiApp/DesignSystem"
        )
    ]
)
