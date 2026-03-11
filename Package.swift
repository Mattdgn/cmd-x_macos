// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CmdX",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "CmdX",
            path: "Sources/CmdX"
        )
    ]
)
