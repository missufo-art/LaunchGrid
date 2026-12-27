// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LaunchGrid",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "LaunchGrid",
            path: "Sources/LaunchGrid",
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
