// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Mockingbird",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "Mockingbird", targets: ["Mockingbird"])
    ],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.6")
    ],
    targets: [
        .executableTarget(
            name: "Mockingbird",
            dependencies: [
                .product(name: "FluidAudio", package: "fluidaudio")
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
