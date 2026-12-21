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
        .package(url: "https://github.com/google-ai-edge/LiteRT-LM", from: "0.20.1")
    ],
    targets: [
        .target(
            name: "NebliiDesignSystem",
            path: "NebliiApp/DesignSystem"
        )
    ]
)
