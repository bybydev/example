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
    .library(
      name: "BYOKVoiceInput",
      targets: ["BYOKVoiceInput"]
    ),
  ],
  dependencies: [
    .package(path: "../BYOKFiles"),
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
        .product(name: "BYOKFiles", package: "BYOKFiles"),
        .product(name: "ZIPFoundation", package: "ZIPFoundation"),
      ],
      path: "Sources/BYOKchatProviderCore",
      resources: [.process("Resources")]
    ),
    .target(
      name: "BYOKVoiceInput",
      path: "Sources/BYOKVoiceInput"
    ),
    .testTarget(
      name: "BYOKchatProviderCoreTests",
      dependencies: ["BYOKchatProviderCore"],
      path: "Tests/BYOKchatProviderCoreTests"
    ),
    .testTarget(
      name: "BYOKVoiceInputTests",
      dependencies: ["BYOKVoiceInput"],
      path: "Tests/BYOKVoiceInputTests"
    ),
  ],
  swiftLanguageModes: [.v6]
)
