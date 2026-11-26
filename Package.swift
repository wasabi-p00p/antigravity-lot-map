// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LotMap",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "LotMap", targets: ["LotMap"])
    ],
    targets: [
        .executableTarget(
            name: "LotMap",
            path: "Sources/LotMap",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
