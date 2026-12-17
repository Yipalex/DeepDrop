// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DeepDrop",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "DeepDrop",
            path: "Sources/DeepDrop"
        ),
        .testTarget(name:"DeepDropTests", dependencies:["DeepDrop"])
    ]
)
