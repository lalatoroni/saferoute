// swift-tools-version: 5.9
import PackageDescription

// iOS-Brücke zu valhalla-mobile (Issue #17). Version fest: Das Kachelformat
// der Routing-Pakete (Valhalla 3.9.2) muss zur Bibliothek passen.
let package = Package(
    name: "saferoute_valhalla",
    platforms: [
        // Vorgabe von valhalla-mobile 0.6.6.
        .iOS("16.4")
    ],
    products: [
        .library(name: "saferoute-valhalla", targets: ["saferoute_valhalla"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/Rallista/valhalla-mobile.git", exact: "0.6.6"),
        .package(
            url: "https://github.com/Rallista/valhalla-openapi-models-swift.git",
            .upToNextMinor(from: "0.6.0")),
    ],
    targets: [
        .target(
            name: "saferoute_valhalla",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "Valhalla", package: "valhalla-mobile"),
                .product(name: "ValhallaConfigModels", package: "valhalla-openapi-models-swift"),
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
