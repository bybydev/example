// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "BYOKchatProviderCore",
  platforms: [
    .iOS(.v26),
    .macOS(.v15),
  ],
  products: [
    .library(
      name: "BYOKchatProviderCore",
      targets: ["BYOKchatProviderCore"]
    ),
  ],
  dependencies: [
    .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.20"),
  ],
  targets: [
    .systemLibrary(
      name: "CSQLite",
      path: "Sources/CSQLite"
    ),
    .target(
      name: "BYOKchatProviderCore",
      dependencies: [
        "CSQLite",
        .product(name: "ZIPFoundation", package: "ZIPFoundation"),
      ],
      path: "Sources/BYOKchatProviderCore",
      resources: [.process("Resources")]
    ),
    .testTarget(
      name: "BYOKchatProviderCoreTests",
      dependencies: ["BYOKchatProviderCore"],
      path: "Tests/BYOKchatProviderCoreTests"
    ),
  ],
  swiftLanguageModes: [.v6]
)
