// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Halo",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Halo",
            path: "Sources/Halo",
            exclude: ["atoms", "molecules", "organisms", "templates"].map { "src/components/\($0)/README.md" },
            linkerSettings: [
                .linkedFramework("Carbon"),
                .linkedFramework("QuickLookThumbnailing"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .testTarget(name: "HaloTests", dependencies: ["Halo"])
    ]
)
