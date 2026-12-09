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
            path: "Sources/Mockingbird",
            resources: [.process("Resources")]
        )
    ],
    swiftLanguageModes: [.v5]
)
