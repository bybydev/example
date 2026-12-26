import Foundation
import Testing

@testable import BYOKFileImport

struct FileImportPolicyTests {
  @Test func rejectsInvalidFilenames() {
    for bad in ["", "   ", ".", "..", "a/b.txt", "file\0name.txt"] {
      #expect(throws: BYOKFileError.invalidFilename(bad)) {
        _ = try FileImportPolicy.validateFilename(bad)
      }
    }
  }

  @Test func rejectsFoldersEmptyFilesAndOversizedFiles() throws {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-import-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    #expect(throws: BYOKFileError.folderNotSupported(filename: tempDir.lastPathComponent)) {
      _ = try FileImporter.read(at: tempDir, options: FileImportOptions(startAccessingSecurityScopedResource: false))
    }

    let emptyURL = tempDir.appendingPathComponent("empty.txt")
    try Data().write(to: emptyURL)
    #expect(throws: BYOKFileError.emptyFile(filename: "empty.txt")) {
      _ = try FileImporter.read(
        at: emptyURL,
        options: FileImportOptions(rejectEmptyFiles: true, startAccessingSecurityScopedResource: false)
      )
    }

    let bigURL = tempDir.appendingPathComponent("big.txt")
    try Data(repeating: 0x41, count: 2_048).write(to: bigURL)
    #expect(
      throws: BYOKFileError.fileTooLarge(filename: "big.txt", actualBytes: 2_048, maxBytes: 1_024)
    ) {
      _ = try FileImporter.read(
        at: bigURL,
        options: FileImportOptions(maxBytes: 1_024, startAccessingSecurityScopedResource: false)
      )
    }
  }

  @Test func importsSwiftFileAsSourceCode() throws {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-import-swift-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let fileURL = tempDir.appendingPathComponent("Example.swift")
    try Data("struct Example {}\n".utf8).write(to: fileURL)

    let imported = try FileImporter.read(
      at: fileURL,
      options: FileImportOptions(startAccessingSecurityScopedResource: false)
    )
    #expect(imported.filename == "Example.swift")
    #expect(imported.format == .sourceCode)
    #expect(imported.isTextLike == true)
    #expect(imported.isImage == false)
    #expect(imported.byteCount == 18)
  }
}
