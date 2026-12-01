// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "GenkoCore",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(name: "GenkoCore", targets: ["GenkoCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.9.0"),
        .package(url: "https://github.com/swiftlang/swift-cmark.git", from: "0.9.0"),
    ],
    targets: [
        .target(
            name: "GenkoCore",
            dependencies: [
                .product(name: "Markdown", package: "swift-markdown"),
                .product(name: "cmark-gfm", package: "swift-cmark"),
                .product(name: "cmark-gfm-extensions", package: "swift-cmark"),
            ]
        ),
        .testTarget(
            name: "GenkoCoreTests",
            dependencies: ["GenkoCore"]
        ),
    ]
)
