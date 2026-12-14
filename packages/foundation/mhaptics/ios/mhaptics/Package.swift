// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "mhaptics",
    platforms: [
        .iOS("16.0")
    ],
    products: [
        .library(name: "mhaptics", targets: ["mhaptics"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "mhaptics",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ]
        )
    ]
)
