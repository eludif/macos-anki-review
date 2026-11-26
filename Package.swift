// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AnkiReview",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "AnkiReviewCore"),
        .executableTarget(name: "AnkiReview", dependencies: ["AnkiReviewCore"]),
        .testTarget(name: "AnkiReviewCoreTests", dependencies: ["AnkiReviewCore"]),
    ]
)
