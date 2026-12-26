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
    targets: [
        .target(
            name: "NebliiDesignSystem",
            path: "NebliiApp/DesignSystem"
        )
    ]
)
