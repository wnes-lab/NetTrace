// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "NetTrace", platforms: [.macOS(.v14)], targets: [
    .executableTarget(name: "NetTrace"),
    .testTarget(name: "NetTraceTests", dependencies: ["NetTrace"])
])
