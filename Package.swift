// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mockingbird",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "Mockingbird", targets: ["Mockingbird"])
    ],
    targets: [
        .executableTarget(
            name: "Mockingbird",
            dependencies: [
                .product(name: "FluidAudio", package: "FluidAudio")
            ],
            path: "Sources/Mockingbird"
        ),
        .testTarget(
            name: "MockingbirdTests",
            dependencies: ["Mockingbird"],
            path: "Tests/MockingbirdTests"
        )
    ],
    swiftLanguageModes: [.v5]
)
