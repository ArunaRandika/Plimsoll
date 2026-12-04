// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PlimsollCore",
    platforms: [.macOS(.v15)],
    products: [
        // Everything the menu bar app needs.
        .library(name: "PlimsollCore", type: .static, targets: ["PlimsollDomain", "PlimsollStorage", "PlimsollCLI"]),
        // What the sandboxed widget may link: no subprocess or network code.
        .library(name: "PlimsollWidgetSupport", type: .static, targets: ["PlimsollDomain", "PlimsollStorage"]),
        .executable(name: "plimsoll-probe", targets: ["plimsoll-probe"]),
    ],
    targets: [
        .target(name: "PlimsollDomain"),
        .target(name: "PlimsollStorage", dependencies: ["PlimsollDomain"]),
        .target(name: "PlimsollCLI", dependencies: ["PlimsollDomain", "PlimsollStorage"]),
        .executableTarget(name: "plimsoll-probe", dependencies: ["PlimsollCLI", "PlimsollStorage"]),
        .testTarget(name: "PlimsollCoreTests", dependencies: ["PlimsollDomain", "PlimsollStorage", "PlimsollCLI"]),
    ],
    swiftLanguageModes: [.v6]
)
