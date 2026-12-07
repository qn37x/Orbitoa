// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Tiimo",
    platforms: [
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "TiimoDesignSystem",
            targets: ["TiimoDesignSystem"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/google-ai-edge/LiteRT-LM", from: "0.20.1")
    ],
    targets: [
        .target(
            name: "TiimoDesignSystem",
            path: "TiimoApp/DesignSystem"
        )
    ]
)
