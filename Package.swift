// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Livii",
    platforms: [
        .iOS(.v26)
    ],
    products: [
        .library(
            name: "LiviiDesignSystem",
            targets: ["LiviiDesignSystem"]
        )
    ],
    targets: [
        .target(
            name: "LiviiDesignSystem",
            path: "LiviiApp/DesignSystem"
        )
    ]
)
