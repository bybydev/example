// swift-tools-version: 6.2
import PackageDescription

let package = Package(
  name: "BYOKFiles",
  platforms: [
    .iOS(.v26),
    .macOS(.v15),
  ],
  products: [
    .library(
      name: "BYOKFileImport",
      targets: ["BYOKFileImport"]
    ),
    .library(
      name: "BYOKFiles",
      targets: ["BYOKFiles"]
    ),
  ],
  dependencies: [
    .package(url: "https://github.com/hoangbkit/PDFKitAudio.git", exact: "1.2.1"),
    .package(url: "https://github.com/hoangbkit/TextExtractor.git", exact: "1.2.0"),
    .package(url: "https://github.com/hoangbkit/EpubKit.git", exact: "1.1.0"),
    .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.20"),
  ],
  targets: [
    .target(
      name: "BYOKFileImport",
      path: "Sources/BYOKFileImport"
    ),
    .target(
      name: "BYOKFiles",
      dependencies: [
        "BYOKFileImport",
        .product(name: "PDFKitAudio", package: "PDFKitAudio"),
        .product(name: "TextExtractor", package: "TextExtractor"),
        .product(name: "EpubKit", package: "EpubKit"),
      ],
      path: "Sources/BYOKFiles"
    ),
    .testTarget(
      name: "BYOKFileImportTests",
      dependencies: ["BYOKFileImport"],
      path: "Tests/BYOKFileImportTests"
    ),
    .testTarget(
      name: "BYOKFilesTests",
      dependencies: [
        "BYOKFiles",
        "BYOKFileImport",
        .product(name: "ZIPFoundation", package: "ZIPFoundation"),
      ],
      path: "Tests/BYOKFilesTests"
    ),
  ],
  swiftLanguageModes: [.v6]
)
