// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VipleChatMe",
    platforms: [
        .iOS(.v18)
    ],
    products: [
        .library(
            name: "VipleChatMe",
            targets: ["VipleChatMe"]
        )
    ],
    targets: [
        .target(
            name: "VipleChatMe",
            path: "Sources"
        )
    ]
)
