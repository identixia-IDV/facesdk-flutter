// swift-tools-version: 5.9
// Flutter plugin (bindings only). Native engine: facesdk-ios @ 1.3.0 → IdentixiaFaceEngine.
// Do not vendor XCFrameworks or engine Swift sources in this repo.

import PackageDescription

let package = Package(
    name: "identixia_facesdk",
    platforms: [.iOS(.v15)],
    products: [
        .library(name: "identixia-facesdk", targets: ["identixia_facesdk"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/identixia-IDV/facesdk-ios.git", exact: "1.3.0"),
    ],
    targets: [
        .target(
            name: "identixia_facesdk",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "IdentixiaFaceEngine", package: "facesdk-ios"),
                // Ready-made SwiftUI flows, presented by FaceFlowPresenter.
                .product(name: "IdentixiaFaceUI", package: "facesdk-ios"),
            ],
            path: "Sources/identixia_facesdk"
        ),
    ]
)