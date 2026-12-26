import BYOKFileImport
import Foundation
import PDFKitAudio

struct PDFDocumentReader: DocumentReading {
  func canRead(format: BYOKFileFormat) -> Bool {
    format == .pdf
  }

  func extract(
    from source: DocumentSource,
    filename: String,
    mimeType: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let ocrMode: OCROptions = switch options.pdfOCRMode {
    case .auto: .auto
    case .always: .always
    case .never: .never
    }

    let ocrConfig = PdfOCRConfiguration(
      mode: ocrMode,
      recognitionLanguages: options.pdfRecognitionLanguages,
      automaticallyDetectsLanguage: options.pdfRecognitionLanguages.isEmpty
    )

    let parserConfig = PdfParserConfiguration(
      ocr: ocrConfig,
      layout: PdfLayoutConfiguration(mode: .auto),
      cleanup: .minimal,
      extractCoverImage: false,
      retainNativeText: false
    )

    let parser = PdfParser(configuration: parserConfig)
    let book: PdfBook
    do {
      switch source {
      case .fileURL(let url):
        book = try await parser.parseAsync(at: url)
      case .data(let data):
        book = try await parser.parseAsync(data: data)
      }
    } catch is CancellationError {
      throw BYOKFileError.cancelled
    } catch let error as PdfError {
      switch error {
      case .passwordProtected:
        throw BYOKFileError.encryptedDocument(filename: filename)
      case .fileNotFound:
        throw BYOKFileError.unreadableFile(filename: filename, reason: error.localizedDescription)
      case .invalidPDF:
        throw BYOKFileError.extractionFailed(filename: filename, reason: error.localizedDescription)
      }
    } catch {
      throw BYOKFileError.extractionFailed(filename: filename, reason: error.localizedDescription)
    }

    var units: [ExtractedUnit] = []
    var ocrPageCount = 0
    var emptyPageCount = 0

    for page in book.pages {
      let pageNumber = page.pageIndex + 1
      let provenance: ExtractionProvenance = switch page.extractionSource {
      case .native: .native
      case .ocr: .ocr
      case .empty: .empty
      }

      if provenance == .ocr { ocrPageCount += 1 }

      let pageText: String
      switch options.pdfOutputStyle {
      case .plainText:
        pageText = page.text.trimmingCharacters(in: .whitespacesAndNewlines)
      case .markdown:
        let pageChapter = PdfSemanticChapter(
          id: "page-\(pageNumber)",
          title: "",
          order: page.pageIndex,
          elements: page.elements
        )
        let rendered = pageChapter.toMarkdown().trimmingCharacters(in: .whitespacesAndNewlines)
        pageText = rendered.isEmpty
          ? page.text.trimmingCharacters(in: .whitespacesAndNewlines)
          : rendered
      }

      if pageText.isEmpty {
        emptyPageCount += 1
        continue
      }

      units.append(
        ExtractedUnit(
          location: .page(pageNumber),
          title: nil,
          text: pageText,
          provenance: provenance
        )
      )
    }

    guard !units.isEmpty else {
      throw BYOKFileError.noReadableContent(filename: filename)
    }

    var warnings: [ExtractionWarning] = []
    if ocrPageCount > 0 {
      warnings.append(
        ExtractionWarning(
          code: .ocrUsed,
          message: "Vision OCR was used on \(ocrPageCount) of \(book.pages.count) pages."
        )
      )
    }
    if emptyPageCount > 0 {
      warnings.append(
        ExtractionWarning(
          code: .emptyPages,
          message: "\(emptyPageCount) of \(book.pages.count) pages contained no extractable text."
        )
      )
    }

    let totalPages = max(book.metadata.pageCount, book.pages.count)
    var metadata: [String: String] = [:]
    if totalPages > 0 {
      metadata[DocumentMetadataKey.pageCount] = String(totalPages)
    }
    let authors = book.metadata.authors
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
    if !authors.isEmpty {
      metadata[DocumentMetadataKey.author] = authors.joined(separator: ", ")
    }
    if let subject = book.metadata.subject?.trimmingCharacters(in: .whitespacesAndNewlines),
      !subject.isEmpty
    {
      metadata[DocumentMetadataKey.subject] = subject
    }
    if let language = book.metadata.detectedLanguage?.trimmingCharacters(in: .whitespacesAndNewlines),
      !language.isEmpty
    {
      metadata[DocumentMetadataKey.language] = language
    }

    let trimmedTitle = book.metadata.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let resolvedTitle: String? = (trimmedTitle.isEmpty || trimmedTitle == "Untitled") ? nil : trimmedTitle
    return ExtractedDocument(
      filename: filename,
      format: .pdf,
      title: resolvedTitle,
      metadata: metadata,
      units: units,
      warnings: warnings
    )
  }
}
