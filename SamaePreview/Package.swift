// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SamaePreview",
    platforms: [.iOS("26.0")],
    products: [.library(name: "SamaePreview", targets: ["SamaePreview"])],
    targets: [
        .target(name: "SamaePreview", path: "Sources",
                exclude: ["Resources", "Widgets"],
                sources: ["App/AnimatedImageView.swift", "SamaeStudio/Helpers/MotionTiltManager.swift"]),
        .testTarget(name: "SamaePreviewTests", dependencies: ["SamaePreview"], path: "Tests")
    ]
)
