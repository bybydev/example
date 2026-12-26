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
      throw BYOKFileError.noReadableContent(filename: filename)
    }

    try Task.checkCancellation()

    let extractedAudioURL = FileManager.default.temporaryDirectory
      .appendingPathComponent("byok-video-audio-\(UUID().uuidString).m4a")
    defer {
      try? FileManager.default.removeItem(at: extractedAudioURL)
    }

    guard let exportSession = AVAssetExportSession(
      asset: asset,
      presetName: AVAssetExportPresetAppleM4A
    ) else {
      throw BYOKFileError.extractionFailed(
        filename: filename,
        reason: "Could not create audio export session for video."
      )
    }

    do {
      try await exportSession.export(to: extractedAudioURL, as: .m4a)
    } catch is CancellationError {
      throw BYOKFileError.cancelled
    } catch {
      throw BYOKFileError.extractionFailed(
        filename: filename,
        reason: "Could not extract audio track from video: \(error.localizedDescription)"
      )
    }

    return try await audioReader.extractAudioFile(
      at: extractedAudioURL,
      filename: filename,
      format: .video,
      options: options,
      overrideDuration: durationSeconds,
      overrideTitle: assetTitle,
      overrideAuthor: assetAuthor
    )
  }
}
