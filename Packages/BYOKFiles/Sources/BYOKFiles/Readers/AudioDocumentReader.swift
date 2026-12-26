import AVFAudio
import AVFoundation
import BYOKFileImport
import Foundation
import Speech

public struct MediaTranscriptSegment: Sendable, Equatable {
  public let text: String
  public let startTime: TimeInterval?
  public let endTime: TimeInterval?

  public init(text: String, startTime: TimeInterval? = nil, endTime: TimeInterval? = nil) {
    self.text = text
    self.startTime = startTime
    self.endTime = endTime
  }
}

public protocol AudioTranscribing: Sendable {
  func transcribe(fileURL: URL, locale: Locale) async throws -> [MediaTranscriptSegment]
}

/// On-device Apple Speech file transcriber:
/// - Uses `SpeechAnalyzer` + `SpeechTranscriber` on iOS 26+ / macOS 26+ when supported.
/// - Falls back to `SFSpeechURLRecognitionRequest` on macOS 15 or unsupported locales.
public struct AppleAudioTranscriber: AudioTranscribing {
  public init() {}

  public func transcribe(fileURL: URL, locale: Locale) async throws -> [MediaTranscriptSegment] {
    try Task.checkCancellation()

    if #available(iOS 26.0, macOS 26.0, *),
      SpeechTranscriber.isAvailable,
      let supportedLocale = await Self.resolveSpeechTranscriberLocale(for: locale)
    {
      return try await Self.transcribeWithSpeechAnalyzer(fileURL: fileURL, locale: supportedLocale)
    }

    return try await Self.transcribeWithLegacyRecognizer(fileURL: fileURL, locale: locale)
  }

  @available(iOS 26.0, macOS 26.0, *)
  private static func resolveSpeechTranscriberLocale(for locale: Locale) async -> Locale? {
    if let exact = await SpeechTranscriber.supportedLocale(equivalentTo: locale) {
      return exact
    }
    if let languageCode = locale.language.languageCode?.identifier {
      let languageOnly = Locale(identifier: languageCode)
      if let matched = await SpeechTranscriber.supportedLocale(equivalentTo: languageOnly) {
        return matched
      }
    }
    return nil
  }

  @available(iOS 26.0, macOS 26.0, *)
  private static func transcribeWithSpeechAnalyzer(
    fileURL: URL,
    locale: Locale
  ) async throws -> [MediaTranscriptSegment] {
    let transcriber = SpeechTranscriber(
      locale: locale,
      transcriptionOptions: [],
      reportingOptions: [],
      attributeOptions: []
    )

    if let installRequest = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
      try Task.checkCancellation()
      try await installRequest.downloadAndInstall()
    }

    try Task.checkCancellation()

    guard let targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
      throw BYOKFileError.extractionFailed(
        filename: fileURL.lastPathComponent,
        reason: "On-device speech recognition format is unavailable."
      )
    }

    let (inputSequence, inputContinuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
    let analyzer = SpeechAnalyzer(modules: [transcriber])

    let resultsTask = Task<[MediaTranscriptSegment], Error> {
      var segments: [MediaTranscriptSegment] = []
      for try await result in transcriber.results {
        try Task.checkCancellation()
        guard result.isFinal else { continue }
        let text = String(result.text.characters).trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty {
          segments.append(MediaTranscriptSegment(text: text))
        }
      }
      return segments
    }

    return try await withTaskCancellationHandler {
      try await analyzer.start(inputSequence: inputSequence)

      do {
        try feedAudioFile(
          at: fileURL,
          targetFormat: targetFormat,
          continuation: inputContinuation
        )
        inputContinuation.finish()
        try await analyzer.finalizeAndFinishThroughEndOfInput()
        return try await resultsTask.value
      } catch {
        inputContinuation.finish()
        resultsTask.cancel()
        await analyzer.cancelAndFinishNow()
        throw error
      }
    } onCancel: {
      inputContinuation.finish()
      resultsTask.cancel()
      Task {
        await analyzer.cancelAndFinishNow()
      }
    }
  }

  @available(iOS 26.0, macOS 26.0, *)
  private static func feedAudioFile(
    at fileURL: URL,
    targetFormat: AVAudioFormat,
    continuation: AsyncStream<AnalyzerInput>.Continuation
  ) throws {
    let audioFile = try AVAudioFile(forReading: fileURL)
    let sourceFormat = audioFile.processingFormat
    let converter: AVAudioConverter?
    if sourceFormat == targetFormat {
      converter = nil
    } else {
      guard let created = AVAudioConverter(from: sourceFormat, to: targetFormat) else {
        throw BYOKFileError.extractionFailed(
          filename: fileURL.lastPathComponent,
          reason: "Could not configure audio format converter for speech recognition."
        )
      }
      converter = created
    }

    let chunkSize: AVAudioFrameCount = 8_192
    while audioFile.framePosition < audioFile.length {
      try Task.checkCancellation()

      guard let readBuffer = AVAudioPCMBuffer(pcmFormat: sourceFormat, frameCapacity: chunkSize) else {
        break
      }
      try audioFile.read(into: readBuffer)
      guard readBuffer.frameLength > 0 else { break }

      if let converter {
        let ratio = targetFormat.sampleRate / max(1, sourceFormat.sampleRate)
        let capacity = max(1, AVAudioFrameCount(ceil(Double(readBuffer.frameLength) * ratio)) + 64)
        guard let converted = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else {
          continue
        }
        var didProvide = false
        var conversionError: NSError?
        let status = converter.convert(to: converted, error: &conversionError) { _, outStatus in
          if didProvide {
            outStatus.pointee = .noDataNow
            return nil
          }
          didProvide = true
          outStatus.pointee = .haveData
          return readBuffer
        }
        if conversionError == nil, status != .error, converted.frameLength > 0 {
          continuation.yield(AnalyzerInput(buffer: converted))
        }
      } else {
        continuation.yield(AnalyzerInput(buffer: readBuffer))
      }
    }
  }

  private static func transcribeWithLegacyRecognizer(
    fileURL: URL,
    locale: Locale
  ) async throws -> [MediaTranscriptSegment] {
    let authorized = await ensureLegacySpeechAuthorization()
    guard authorized else {
      throw BYOKFileError.extractionFailed(
        filename: fileURL.lastPathComponent,
        reason: "Speech recognition permission is required to transcribe audio files."
      )
    }

    try Task.checkCancellation()

    guard let recognizer = SFSpeechRecognizer(locale: locale)
      ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    else {
      throw BYOKFileError.extractionFailed(
        filename: fileURL.lastPathComponent,
        reason: "Speech recognition is not available for the selected language."
      )
    }
    guard recognizer.isAvailable else {
      throw BYOKFileError.extractionFailed(
        filename: fileURL.lastPathComponent,
        reason: "On-device speech recognition is currently unavailable."
      )
    }

    let request = SFSpeechURLRecognitionRequest(url: fileURL)
    request.shouldReportPartialResults = false
    request.addsPunctuation = true
    request.taskHint = .dictation
    if recognizer.supportsOnDeviceRecognition {
      request.requiresOnDeviceRecognition = true
    }

    final class TaskState: @unchecked Sendable {
      private let lock = NSLock()
      private var task: SFSpeechRecognitionTask?
      private var hasResumed = false
      private var cancelled = false

      func setTask(_ task: SFSpeechRecognitionTask) {
        lock.lock()
        self.task = task
        let shouldCancel = cancelled
        lock.unlock()
        if shouldCancel {
          task.cancel()
        }
      }

      func cancel() {
        lock.lock()
        cancelled = true
        let active = task
        lock.unlock()
        active?.cancel()
      }

      func isCancelled() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
      }

      func claimResume() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !hasResumed else { return false }
        hasResumed = true
        return true
      }
    }

    let state = TaskState()
    return try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        let recognitionTask = recognizer.recognitionTask(with: request) { result, error in
          if let error {
            if state.claimResume() {
              if state.isCancelled() {
                continuation.resume(throwing: CancellationError())
              } else {
                continuation.resume(throwing: error)
              }
            }
            return
          }
          guard let result, result.isFinal else { return }
          if state.claimResume() {
            let segments = Self.segments(from: result.bestTranscription)
            continuation.resume(returning: segments)
          }
        }
        state.setTask(recognitionTask)
      }
    } onCancel: {
      state.cancel()
    }
  }

  private static func ensureLegacySpeechAuthorization() async -> Bool {
    switch SFSpeechRecognizer.authorizationStatus() {
    case .authorized:
      return true
    case .denied, .restricted:
      return false
    case .notDetermined:
      return await withCheckedContinuation { continuation in
        SFSpeechRecognizer.requestAuthorization { status in
          continuation.resume(returning: status == .authorized)
        }
      }
    @unknown default:
      return false
    }
  }

  private static func segments(from transcription: SFTranscription) -> [MediaTranscriptSegment] {
    let raw = transcription.segments
    guard !raw.isEmpty else {
      let full = transcription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
      return full.isEmpty ? [] : [MediaTranscriptSegment(text: full)]
    }

    // Group word-level SFTranscriptionSegments into ~30-second chunks.
    var grouped: [MediaTranscriptSegment] = []
    var currentWords: [String] = []
    var chunkStart = raw[0].timestamp
    var chunkEnd = raw[0].timestamp + raw[0].duration

    for segment in raw {
      let word = segment.substring.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !word.isEmpty else { continue }
      let segEnd = segment.timestamp + segment.duration
      if !currentWords.isEmpty, segment.timestamp - chunkStart >= 30 {
        grouped.append(
          MediaTranscriptSegment(
            text: currentWords.joined(separator: " "),
            startTime: chunkStart,
            endTime: chunkEnd
          )
        )
        currentWords = [word]
        chunkStart = segment.timestamp
        chunkEnd = segEnd
      } else {
        currentWords.append(word)
        chunkEnd = max(chunkEnd, segEnd)
      }
    }

    if !currentWords.isEmpty {
      grouped.append(
        MediaTranscriptSegment(
          text: currentWords.joined(separator: " "),
          startTime: chunkStart,
          endTime: chunkEnd
        )
      )
    }

    return grouped
  }
}

/// Extracts audio metadata and local speech transcripts using Apple `AVFoundation`
/// and `Speech` with zero third-party dependencies.
public struct AudioDocumentReader: DocumentReading {
  private let transcriber: any AudioTranscribing

  public init(transcriber: any AudioTranscribing = AppleAudioTranscriber()) {
    self.transcriber = transcriber
  }

  public func canRead(format: BYOKFileFormat) -> Bool {
    format == .audio
  }

  public func extract(
    from source: DocumentSource,
    filename: String,
    mimeType: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let prepared = try MediaFileMaterializer.materializeURL(
      from: source,
      filename: filename,
      fallbackExtension: "m4a"
    )
    defer { prepared.cleanup() }

    return try await extractAudioFile(
      at: prepared.url,
      filename: filename,
      format: format,
      options: options
    )
  }

  func extractAudioFile(
    at audioURL: URL,
    filename: String,
    format: BYOKFileFormat,
    options: DocumentExtractionOptions,
    overrideDuration: TimeInterval? = nil,
    overrideTitle: String? = nil,
    overrideAuthor: String? = nil
  ) async throws -> ExtractedDocument {
    try Task.checkCancellation()

    let asset = AVURLAsset(url: audioURL)
    let durationSeconds: TimeInterval?
    if let overrideDuration, overrideDuration.isFinite, overrideDuration > 0 {
      durationSeconds = overrideDuration
    } else if let loaded = try? await asset.load(.duration) {
      let seconds = CMTimeGetSeconds(loaded)
      durationSeconds = (seconds.isFinite && seconds > 0) ? seconds : nil
    } else {
      durationSeconds = nil
    }

    let (assetTitle, assetAuthor) = await Self.loadCommonMetadata(from: asset)
    let locale = options.speechLocaleIdentifier.map(Locale.init(identifier:)) ?? Locale.current

    let segments: [MediaTranscriptSegment]
    do {
      segments = try await transcriber.transcribe(fileURL: audioURL, locale: locale)
    } catch is CancellationError {
      throw BYOKFileError.cancelled
    } catch let error as BYOKFileError {
      throw error
    } catch {
      throw BYOKFileError.extractionFailed(filename: filename, reason: error.localizedDescription)
    }

    let units = Self.buildUnits(from: segments, duration: durationSeconds)
    guard !units.isEmpty else {
      throw BYOKFileError.noReadableContent(filename: filename)
    }

    var metadata: [String: String] = [:]
    if let durationSeconds {
      metadata[DocumentMetadataKey.duration] = Self.formatTimestamp(durationSeconds)
    }
    if let author = (overrideAuthor ?? assetAuthor)?.trimmingCharacters(in: .whitespacesAndNewlines),
      !author.isEmpty
    {
      metadata[DocumentMetadataKey.author] = author
    }

    let resolvedTitle = (overrideTitle ?? assetTitle)?.trimmingCharacters(in: .whitespacesAndNewlines)
    return ExtractedDocument(
      filename: filename,
      format: format,
      title: resolvedTitle?.isEmpty == true ? nil : resolvedTitle,
      metadata: metadata,
      units: units
    )
  }

  static func loadCommonMetadata(from asset: AVURLAsset) async -> (title: String?, author: String?) {
    guard let items = try? await asset.load(.commonMetadata) else {
      return (nil, nil)
    }
    var title: String?
    var author: String?
    for item in items {
      guard let key = item.commonKey else { continue }
      if key == .commonKeyTitle, title == nil {
        title = try? await item.load(.stringValue)
      } else if key == .commonKeyArtist, author == nil {
        author = try? await item.load(.stringValue)
      }
    }
    return (title, author)
  }

  static func formatTimestamp(_ seconds: TimeInterval) -> String {
    let totalSeconds = max(0, Int(seconds.rounded(.down)))
    let hours = totalSeconds / 3_600
    let minutes = (totalSeconds % 3_600) / 60
    let secs = totalSeconds % 60
    if hours > 0 {
      return String(format: "%02d:%02d:%02d", hours, minutes, secs)
    }
    return String(format: "%02d:%02d", minutes, secs)
  }

  private static func buildUnits(
    from segments: [MediaTranscriptSegment],
    duration: TimeInterval?
  ) -> [ExtractedUnit] {
    let nonEmpty = segments.filter { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    guard !nonEmpty.isEmpty else { return [] }

    let hasTimestamps = nonEmpty.contains { $0.startTime != nil }
    if hasTimestamps {
      var units: [ExtractedUnit] = []
      var batchLines: [String] = []
      var batchStart: TimeInterval?
      var batchEnd: TimeInterval?
      var batchChars = 0

      for segment in nonEmpty {
        let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = segment.startTime.map { "[\(formatTimestamp($0))] \(text)" } ?? text

        let exceedsTimeWindow: Bool
        if let start = batchStart, let segStart = segment.startTime {
          exceedsTimeWindow = (segStart - start) >= 60
        } else {
          exceedsTimeWindow = false
        }

        if !batchLines.isEmpty && (exceedsTimeWindow || batchChars + line.count > 2_500) {
          units.append(makeTimedUnit(lines: batchLines, start: batchStart, end: batchEnd, index: units.count + 1))
          batchLines = [line]
          batchStart = segment.startTime
          batchEnd = segment.endTime ?? segment.startTime
          batchChars = line.count
        } else {
          if batchStart == nil { batchStart = segment.startTime }
          batchEnd = segment.endTime ?? segment.startTime ?? batchEnd
          batchLines.append(line)
          batchChars += line.count
        }
      }

      if !batchLines.isEmpty {
        units.append(makeTimedUnit(lines: batchLines, start: batchStart, end: batchEnd, index: units.count + 1))
      }
      return units
    }

    // Untimed final transcript segments: group into clean bounded units.
    let combined = nonEmpty
      .map { $0.text.trimmingCharacters(in: .whitespacesAndNewlines) }
      .joined(separator: "\n\n")

    if combined.count <= 3_000 {
      let location: DocumentLocation = duration.map { .timestamp("00:00–\(formatTimestamp($0))") }
        ?? .paragraph(1)
      return [ExtractedUnit(location: location, title: nil, text: combined, provenance: .native)]
    }

    var units: [ExtractedUnit] = []
    var current: [String] = []
    var chars = 0
    for segment in nonEmpty {
      let text = segment.text.trimmingCharacters(in: .whitespacesAndNewlines)
      if !current.isEmpty, chars + text.count > 3_000 {
        units.append(
          ExtractedUnit(
            location: .paragraph(units.count + 1),
            title: nil,
            text: current.joined(separator: "\n\n"),
            provenance: .native
          )
        )
        current = [text]
        chars = text.count
      } else {
        current.append(text)
        chars += text.count
      }
    }
    if !current.isEmpty {
      units.append(
        ExtractedUnit(
          location: .paragraph(units.count + 1),
          title: nil,
          text: current.joined(separator: "\n\n"),
          provenance: .native
        )
      )
    }
    return units
  }

  private static func makeTimedUnit(
    lines: [String],
    start: TimeInterval?,
    end: TimeInterval?,
    index: Int
  ) -> ExtractedUnit {
    let label: String
    if let start, let end, end > start {
      label = "\(formatTimestamp(start))–\(formatTimestamp(end))"
    } else if let start {
      label = formatTimestamp(start)
    } else {
      label = "Segment \(index)"
    }
    return ExtractedUnit(
      location: .timestamp(label),
      title: nil,
      text: lines.joined(separator: "\n"),
      provenance: .native
    )
  }
}

/// Ensures media files always have a valid file extension on disk for `AVFoundation`
/// and `Speech` (crucial for extensionless UUID blobs in `files-v1/<uuid>`).
enum MediaFileMaterializer {
  struct MaterializedFile {
    let url: URL
    private let temporaryURL: URL?

    init(url: URL, temporaryURL: URL?) {
      self.url = url
      self.temporaryURL = temporaryURL
    }

    func cleanup() {
      if let temporaryURL {
        try? FileManager.default.removeItem(at: temporaryURL)
      }
    }
  }

  static func materializeURL(
    from source: DocumentSource,
    filename: String,
    fallbackExtension: String
  ) throws -> MaterializedFile {
    let rawExt = (filename as NSString).pathExtension.lowercased()
    let ext = rawExt.isEmpty ? fallbackExtension : rawExt

    switch source {
    case .fileURL(let url):
      if !url.pathExtension.isEmpty {
        return MaterializedFile(url: url, temporaryURL: nil)
      }
      let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("byok-media-\(UUID().uuidString).\(ext)")
      do {
        try FileManager.default.linkItem(at: url, to: tempURL)
      } catch {
        try FileManager.default.copyItem(at: url, to: tempURL)
      }
      return MaterializedFile(url: tempURL, temporaryURL: tempURL)

    case .data(let data):
      let tempURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("byok-media-\(UUID().uuidString).\(ext)")
      try data.write(to: tempURL, options: .atomic)
      return MaterializedFile(url: tempURL, temporaryURL: tempURL)
    }
  }
}
