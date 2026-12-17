// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Orbitoa",
    platforms: [
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "OrbitoaDesignSystem",
            targets: ["OrbitoaDesignSystem"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/google-ai-edge/LiteRT-LM", from: "0.20.1")
    ],
    targets: [
        .target(
            name: "OrbitoaDesignSystem",
            path: "OrbitoaApp/DesignSystem"
        )
    ]
)
