// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Yolloa",
    platforms: [
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "YolloaDesignSystem",
            targets: ["YolloaDesignSystem"]
        )
    ],
    dependencies: [
        .package(url: "https://github.com/google-ai-edge/LiteRT-LM", from: "0.20.1")
    ],
    targets: [
        .target(
            name: "YolloaDesignSystem",
            path: "YolloaApp/DesignSystem"
        )
    ]
)
