// swift-tools-version: 6.4
import PackageDescription

let package = Package(
    name: "OpenUIApple",
    platforms: [.macOS(.v14), .iOS(.v17), .watchOS(.v10), .visionOS("26.0")],
    products: [
        .library(name: "OpenUIApple", targets: ["OpenUIApple"]),
        .library(name: "OpenUIAppleWidgets", targets: ["OpenUIAppleWidgets"]),
        .executable(name: "Playground", targets: ["Playground"])
    ],
    dependencies: [.package(url: "https://github.com/thesysdev/openui.git", exact: "1.3.0")],
    targets: [
        .target(name: "OpenUIAppleWidgets"),
        .target(name: "OpenUIApple", dependencies: ["OpenUIAppleWidgets", .product(name: "OpenUILang", package: "openui")]),
        .executableTarget(name: "DeliveryBoard", dependencies: ["OpenUIApple"], path: "Examples/Delivery/Mac"),
        .executableTarget(name: "Playground", dependencies: ["OpenUIApple", "OpenUIAppleWidgets"], resources: [.copy("openui-apple.svg"), .copy("GalleryImages")]),
        .testTarget(name: "OpenUIAppleTests", dependencies: ["OpenUIApple", "OpenUIAppleWidgets"], resources: [.copy("Fixtures")])
    ],
    swiftLanguageModes: [.v5]
)
