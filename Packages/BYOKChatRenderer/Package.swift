// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "BYOKChatRenderer",
  platforms: [
    .iOS(.v26),
    .macOS(.v15),
  ],
  products: [
    .library(
      name: "BYOKChatRendererCore",
      targets: ["BYOKChatRendererCore"]
    ),
    .library(
      name: "BYOKChatRendererUIKit",
      targets: ["BYOKChatRendererUIKit"]
    ),
    .library(
      name: "BYOKChatRendererAppKit",
      targets: ["BYOKChatRendererAppKit"]
    ),
  ],
  dependencies: [
    .package(url: "https://github.com/swiftlang/swift-markdown.git", exact: "0.9.0"),
    .package(url: "https://github.com/PhraseHQ/SwaTex.git", exact: "0.6.0"),
  ],
  targets: [
    .target(
      name: "BYOKChatRendererCore",
      dependencies: [
        .product(name: "Markdown", package: "swift-markdown"),
        .product(name: "SwaTex", package: "SwaTex"),
        .product(name: "SwaTexRender", package: "SwaTex"),
      ]
    ),
    .target(
      name: "BYOKChatRendererUIKit",
      dependencies: ["BYOKChatRendererCore"]
    ),
    .target(
      name: "BYOKChatRendererAppKit",
      dependencies: ["BYOKChatRendererCore"]
    ),
    .testTarget(
      name: "BYOKChatRendererCoreTests",
      dependencies: ["BYOKChatRendererCore"]
    ),
  ],
  swiftLanguageModes: [.v6]
)
