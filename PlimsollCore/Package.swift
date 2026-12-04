// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PlimsollCore",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "PlimsollCore", type: .static, targets: ["PlimsollCore"]),
        .executable(name: "plimsoll-probe", targets: ["plimsoll-probe"]),
    ],
    targets: [
        .target(name: "PlimsollCore"),
        .executableTarget(name: "plimsoll-probe", dependencies: ["PlimsollCore"]),
        .testTarget(name: "PlimsollCoreTests", dependencies: ["PlimsollCore"]),
    ],
    swiftLanguageModes: [.v6]
)
