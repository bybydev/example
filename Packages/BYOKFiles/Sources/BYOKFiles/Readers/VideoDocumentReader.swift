import AVFoundation
import BYOKFileImport
import Foundation

/// Extracts the audio track from local video files (`.mp4`, `.mov`, `.m4v`) via
/// Apple `AVFoundation` and delegates transcription to `AudioDocumentReader`.
public struct VideoDocumentReader: DocumentReading {
  private let audioReader: AudioDocumentReader

  public init(audioReader: AudioDocumentReader = AudioDocumentReader()) {
    self.audioReader = audioReader
  }

  public func canRead(format: BYOKFileFormat) -> Bool {
    format == .video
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
      fallbackExtension: "mp4"
    )
    defer { prepared.cleanup() }

    let asset = AVURLAsset(url: prepared.url)

    let durationSeconds: TimeInterval?
    if let loaded = try? await asset.load(.duration) {
      let seconds = CMTimeGetSeconds(loaded)
      durationSeconds = (seconds.isFinite && seconds > 0) ? seconds : nil
    } else {
      durationSeconds = nil
    }

    let (assetTitle, assetAuthor) = await AudioDocumentReader.loadCommonMetadata(from: asset)

    let audioTracks: [AVAssetTrack]
    do {
      audioTracks = try await asset.loadTracks(withMediaType: .audio)
    } catch is CancellationError {
      throw BYOKFileError.cancelled
    } catch {
      throw BYOKFileError.extractionFailed(filename: filename, reason: error.localizedDescription)
    }

    guard !audioTracks.isEmpty else {
      throw BYOKFileError.noAudioTrack(filename: filename)
    }

    try Task.checkCancellation()

    let audioOnlyWarning = ExtractionWarning(
      code: .partialContent,
      message: "Audio transcript only; visual video frames were not included."
    )

    return try await audioReader.extractAudioFile(
      at: prepared.url,
      filename: filename,
      format: .video,
      options: options,
      overrideDuration: durationSeconds,
      overrideTitle: assetTitle,
      overrideAuthor: assetAuthor,
      additionalWarnings: [audioOnlyWarning]
    )
  }
}
