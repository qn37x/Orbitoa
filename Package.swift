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
    targets: [
        .target(
            name: "TiimoDesignSystem",
            path: "TiimoApp/DesignSystem"
        )
    ]
)
