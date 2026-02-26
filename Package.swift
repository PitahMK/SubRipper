// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SubRipper",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SubRipperApp", targets: ["SubRipperApp"])
    ],
    targets: [
        // Core library with all the business logic
        .target(
            name: "SubRipperCore",
            path: "Sources/SubRipperCore",
            resources: [
                .copy("Utilities/FrameDifference.metal")
            ],
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Vision"),
                .linkedFramework("CoreMedia"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreImage"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit")
            ]
        ),
        // SwiftUI macOS app
        .executableTarget(
            name: "SubRipperApp",
            dependencies: ["SubRipperCore"],
            path: "Sources/SubRipperApp",
            linkerSettings: [
                .linkedFramework("SwiftUI"),
                .linkedFramework("AppKit")
            ]
        )
    ]
)
