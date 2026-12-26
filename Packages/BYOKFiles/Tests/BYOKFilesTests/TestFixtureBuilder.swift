import CoreGraphics
import CoreText
import Foundation
import ZIPFoundation

enum TestFixtureBuilder {
  static func makePDF(pages: [String]) -> Data {
    let mutableData = CFDataCreateMutable(nil, 0)!
    let consumer = CGDataConsumer(data: mutableData)!
    var mediaBox = CGRect(x: 0, y: 0, width: 612, height: 792)
    let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil)!
    let font = CTFontCreateWithName("Helvetica" as CFString, 14, nil)
    let attributes: [NSAttributedString.Key: Any] = [
      NSAttributedString.Key(kCTFontAttributeName as String): font,
    ]

    for pageText in pages {
      context.beginPDFPage(nil)
      let attributed = NSAttributedString(string: pageText, attributes: attributes)
      let framesetter = CTFramesetterCreateWithAttributedString(attributed)
      let framePath = CGPath(rect: CGRect(x: 50, y: 50, width: 512, height: 692), transform: nil)
      let frame = CTFramesetterCreateFrame(framesetter, CFRangeMake(0, 0), framePath, nil)
      CTFrameDraw(frame, context)
      context.endPDFPage()
    }

    context.closePDF()
    return mutableData as Data
  }

  static func makeZIP(entries: [(path: String, contents: String)]) throws -> Data {
    let tempDir = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-zip-fixture-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: tempDir) }

    let archiveURL = tempDir.appendingPathComponent("fixture.zip")
    let archive = try Archive(url: archiveURL, accessMode: .create)

    for entry in entries {
      let entryURL = tempDir.appendingPathComponent(entry.path)
      try FileManager.default.createDirectory(
        at: entryURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      try Data(entry.contents.utf8).write(to: entryURL)
      try archive.addEntry(with: entry.path, relativeTo: tempDir, compressionMethod: .deflate)
    }

    return try Data(contentsOf: archiveURL)
  }

  static func makeDOCX(paragraphs: [String]) throws -> Data {
    let body = paragraphs
      .map { "<w:p><w:r><w:t>\($0)</w:t></w:r></w:p>" }
      .joined()

    let documentXML = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
        <w:body>\(body)</w:body>
      </w:document>
      """

    let contentTypes = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="xml" ContentType="application/xml"/>
        <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
      </Types>
      """

    return try makeZIP(entries: [
      ("[Content_Types].xml", contentTypes),
      ("word/document.xml", documentXML),
    ])
  }

  static func makePPTX(slides: [(body: String, notes: String?)]) throws -> Data {
    var entries: [(String, String)] = []
    var sldIds: [String] = []
    var rels: [String] = []

    for (index, slide) in slides.enumerated() {
      let number = index + 1
      let rId = "rId\(number)"
      sldIds.append("<p:sldId id=\"\(255 + number)\" r:id=\"\(rId)\"/>")
      rels.append(
        "<Relationship Id=\"\(rId)\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide\" Target=\"slides/slide\(number).xml\"/>"
      )

      let slideXML = """
        <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
        <p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
          <p:cSld><p:spTree><p:sp><p:txBody><a:p><a:r><a:t>\(slide.body)</a:t></a:r></a:p></p:txBody></p:sp></p:spTree></p:cSld>
        </p:sld>
        """
      entries.append(("ppt/slides/slide\(number).xml", slideXML))

      if let notes = slide.notes {
        let slideRels = """
          <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
          <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
            <Relationship Id="rIdNotes" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/notesSlide" Target="../notesSlides/notesSlide\(number).xml"/>
          </Relationships>
          """
        let notesXML = """
          <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
          <p:notes xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
            <p:cSld><p:spTree><p:sp><p:txBody><a:p><a:r><a:t>\(notes)</a:t></a:r></a:p></p:txBody></p:sp></p:spTree></p:cSld>
          </p:notes>
          """
        entries.append(("ppt/slides/_rels/slide\(number).xml.rels", slideRels))
        entries.append(("ppt/notesSlides/notesSlide\(number).xml", notesXML))
      }
    }

    let presentationXML = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
        <p:sldIdLst>\(sldIds.joined())</p:sldIdLst>
      </p:presentation>
      """

    let presentationRels = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
        \(rels.joined())
      </Relationships>
      """

    let contentTypes = """
      <?xml version="1.0" encoding="UTF-8" standalone="yes"?>
      <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
        <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
        <Default Extension="xml" ContentType="application/xml"/>
      </Types>
      """

    entries.insert(("[Content_Types].xml", contentTypes), at: 0)
    entries.append(("ppt/presentation.xml", presentationXML))
    entries.append(("ppt/_rels/presentation.xml.rels", presentationRels))
    return try makeZIP(entries: entries)
  }

  static func makeODT(heading: String, paragraph: String) throws -> Data {
    let contentXML = """
      <?xml version="1.0" encoding="UTF-8"?>
      <office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0">
        <office:body>
          <office:text>
            <text:h text:outline-level="1">\(heading)</text:h>
            <text:p>\(paragraph)</text:p>
          </office:text>
        </office:body>
      </office:document-content>
      """

    return try makeZIP(entries: [
      ("mimetype", "application/vnd.oasis.opendocument.text"),
      ("content.xml", contentXML),
    ])
  }

  static func makeEPUB(
    title: String,
    creator: String? = nil,
    publisher: String? = nil,
    chapters: [(id: String, title: String, body: String)],
    includeEncryptionXML: Bool = false
  ) throws -> Data {
    let containerXML = """
      <?xml version="1.0" encoding="UTF-8"?>
      <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
        <rootfiles>
          <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
        </rootfiles>
      </container>
      """

    var manifestItems = [
      "<item id=\"nav\" href=\"nav.xhtml\" media-type=\"application/xhtml+xml\" properties=\"nav\"/>",
    ]
    var spineItems: [String] = []
    var navItems: [String] = []
    var entries: [(String, String)] = [
      ("mimetype", "application/epub+zip"),
      ("META-INF/container.xml", containerXML),
    ]

    if includeEncryptionXML {
      entries.append((
        "META-INF/encryption.xml",
        "<encryption xmlns=\"urn:oasis:names:tc:opendocument:xmlns:container\"/>"
      ))
    }

    for chapter in chapters {
      let href = "\(chapter.id).xhtml"
      manifestItems.append("<item id=\"\(chapter.id)\" href=\"\(href)\" media-type=\"application/xhtml+xml\"/>")
      spineItems.append("<itemref idref=\"\(chapter.id)\"/>")
      navItems.append("<li><a href=\"\(href)\">\(chapter.title)</a></li>")

      let xhtml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <html xmlns="http://www.w3.org/1999/xhtml">
          <head><title>\(chapter.title)</title></head>
          <body><h1>\(chapter.title)</h1><p>\(chapter.body)</p></body>
        </html>
        """
      entries.append(("OEBPS/\(href)", xhtml))
    }

    let navXHTML = """
      <?xml version="1.0" encoding="UTF-8"?>
      <html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops">
        <head><title>Navigation</title></head>
        <body>
          <nav epub:type="toc"><ol>\(navItems.joined())</ol></nav>
        </body>
      </html>
      """

    var optionalMetadataLines: [String] = []
    if let creator {
      optionalMetadataLines.append("<dc:creator>\(creator)</dc:creator>")
    }
    if let publisher {
      optionalMetadataLines.append("<dc:publisher>\(publisher)</dc:publisher>")
    }

    let opfXML = """
      <?xml version="1.0" encoding="UTF-8"?>
      <package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid">
        <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
          <dc:identifier id="uid">urn:uuid:12345</dc:identifier>
          <dc:title>\(title)</dc:title>
          \(optionalMetadataLines.joined(separator: "\n          "))
          <dc:language>en</dc:language>
        </metadata>
        <manifest>\(manifestItems.joined())</manifest>
        <spine>\(spineItems.joined())</spine>
      </package>
      """

    entries.append(("OEBPS/nav.xhtml", navXHTML))
    entries.append(("OEBPS/content.opf", opfXML))
    return try makeZIP(entries: entries)
  }
}
