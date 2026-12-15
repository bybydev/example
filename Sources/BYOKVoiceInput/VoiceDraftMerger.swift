import AVFAudio
import Foundation

public nonisolated enum VoiceDraftMerger: Sendable {
  /// Merges a live or finalized speech transcript onto an existing composer draft,
  /// preserving any prior typed text with clean whitespace separation.
  public static func merge(existingDraft: String, transcript: String) -> String {
    let trimmedTranscript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmedTranscript.isEmpty else {
      return existingDraft
    }
    guard !existingDraft.isEmpty else {
      return trimmedTranscript
    }
    if let last = existingDraft.last, last.isWhitespace || last.isNewline {
      return existingDraft + trimmedTranscript
    }
    return existingDraft + " " + trimmedTranscript
  }

  /// Combines committed speech segments with a live volatile segment without
  /// introducing duplicate spaces or smashing adjacent words together.
  public static func combineSegments(committed: String, volatile: String) -> String {
    let trimmedCommitted = committed.trimmingCharacters(in: .whitespacesAndNewlines)
    let trimmedVolatile = volatile.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmedCommitted.isEmpty {
      return trimmedVolatile
    }
    if trimmedVolatile.isEmpty {
      return trimmedCommitted
    }
    if let first = trimmedVolatile.first, ",.!?;:)]}".contains(first) {
      return trimmedCommitted + trimmedVolatile
    }
    return trimmedCommitted + " " + trimmedVolatile
  }

  /// Formats recording duration as `m:ss` (e.g., `0:08`, `1:24`).
  public static func formatElapsed(_ seconds: TimeInterval) -> String {
    let clamped = max(0, Int(seconds.rounded(.down)))
    let minutes = clamped / 60
    let remainder = clamped % 60
    return String(format: "%d:%02d", minutes, remainder)
  }

  /// Computes a normalized `[0, 1]` speech energy level from a PCM audio buffer.
  public static func normalizedAudioLevel(from buffer: AVAudioPCMBuffer) -> Float {
    let frameLength = Int(buffer.frameLength)
    guard frameLength > 0, let channelData = buffer.floatChannelData else {
      return 0
    }
    let samples = channelData[0]
    var sumOfSquares: Float = 0
    for index in 0..<frameLength {
      let sample = samples[index]
      sumOfSquares += sample * sample
    }
    let rms = sqrt(sumOfSquares / Float(frameLength))
    guard rms > 0.000_01 else { return 0 }
    let decibels = 20 * log10(rms)
    let minDB: Float = -50
    let maxDB: Float = -8
    let normalized = (decibels - minDB) / (maxDB - minDB)
    return min(max(normalized, 0), 1)
  }
}
