// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "OpenUIApple",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "OpenUIApple", targets: ["OpenUIApple"]),
        .executable(name: "Playground", targets: ["Playground"])
    ],
    dependencies: [.package(url: "https://github.com/thesysdev/openui.git", exact: "1.3.0")],
    targets: [
        .target(name: "OpenUIApple", dependencies: [.product(name: "OpenUILang", package: "openui")]),
        .executableTarget(name: "Playground", dependencies: ["OpenUIApple"], resources: [.copy("openui-apple.svg")]),
        .testTarget(name: "OpenUIAppleTests", dependencies: ["OpenUIApple"], resources: [.copy("Fixtures")])
    ],
    swiftLanguageModes: [.v5]
)
