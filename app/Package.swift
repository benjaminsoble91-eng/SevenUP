// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SevenUP",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "SevenUP",
            path: "Sources/SevenUP"
        )
    ]
)
