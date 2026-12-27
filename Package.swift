// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Neblii",
    platforms: [
        .iOS(.v26)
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
