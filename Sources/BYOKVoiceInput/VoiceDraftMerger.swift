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

/// Accumulates streaming `SFSpeechRecognizer` results across pauses.
///
/// On iOS 18+ and macOS 15+, on-device `SFSpeechRecognizer` often resets
/// `bestTranscription.formattedString` after a pause instead of appending to the
/// previous phrase. This accumulator commits the prior utterance whenever it detects
/// an utterance reset (empty reset, segment timestamp discontinuity, or post-pause
/// non-prefix replacement) while allowing in-place live revisions of the active phrase.
public nonisolated struct VoiceUtteranceAccumulator: Sendable, Equatable {
  public private(set) var committedText = ""
  public private(set) var currentUtterance = ""
  private var currentFirstTimestamp: TimeInterval?
  private var currentLastEndTimestamp: TimeInterval?
  private var lastUpdateTime: TimeInterval?

  public init() {}

  public var fullTranscript: String {
    VoiceDraftMerger.combineSegments(committed: committedText, volatile: currentUtterance)
  }

  @discardableResult
  public mutating func ingest(
    text: String,
    isFinal: Bool,
    firstSegmentTimestamp: TimeInterval? = nil,
    lastSegmentEndTimestamp: TimeInterval? = nil,
    now: TimeInterval = 0
  ) -> String {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)

    if trimmed.isEmpty {
      if !currentUtterance.isEmpty {
        commitCurrentUtterance()
      }
      return fullTranscript
    }

    if !currentUtterance.isEmpty,
      shouldCommitBeforeReplacing(
        newText: trimmed,
        firstSegmentTimestamp: firstSegmentTimestamp,
        now: now
      )
    {
      commitCurrentUtterance()
    }

    currentUtterance = trimmed
    if let firstSegmentTimestamp, firstSegmentTimestamp > 0 {
      currentFirstTimestamp = firstSegmentTimestamp
    }
    if let lastSegmentEndTimestamp, lastSegmentEndTimestamp > 0 {
      currentLastEndTimestamp = lastSegmentEndTimestamp
    }
    if now > 0 {
      lastUpdateTime = now
    }

    if isFinal {
      commitCurrentUtterance()
    }

    return fullTranscript
  }

  private mutating func commitCurrentUtterance() {
    committedText = VoiceDraftMerger.combineSegments(
      committed: committedText,
      volatile: currentUtterance
    )
    currentUtterance = ""
    currentFirstTimestamp = nil
    currentLastEndTimestamp = nil
    lastUpdateTime = nil
  }

  private func shouldCommitBeforeReplacing(
    newText: String,
    firstSegmentTimestamp: TimeInterval?,
    now: TimeInterval
  ) -> Bool {
    // 1. Segment timestamp discontinuity is the most reliable signal when provided.
    if let prevFirst = currentFirstTimestamp,
      let newFirst = firstSegmentTimestamp,
      prevFirst > 0,
      newFirst > 0
    {
      if newFirst < prevFirst - 0.25 {
        return true
      }
      if let prevEnd = currentLastEndTimestamp,
        prevEnd > 0,
        newFirst >= prevEnd - 0.15,
        newFirst > prevFirst + 0.35
      {
        return true
      }
      return false
    }

    // 2. Fallback heuristic when partial results omit segment timestamps.
    let prevWords = normalizedWords(currentUtterance)
    let newWords = normalizedWords(newText)

    guard !prevWords.isEmpty, !newWords.isEmpty else {
      return false
    }

    // Even if the next sentence starts with the same word (e.g. "I ..."), a
    // multi-word phrase shrinking after a pause indicates an utterance reset.
    if let lastUpdateTime, now > 0, now - lastUpdateTime >= 0.9,
      prevWords.count >= 2, newWords.count < prevWords.count
    {
      return true
    }

    // Exact match or same leading words -> live continuation / punctuation refinement.
    if let prevFirst = prevWords.first, let newFirst = newWords.first,
      prevFirst == newFirst || prevFirst.hasPrefix(newFirst) || newFirst.hasPrefix(prevFirst)
    {
      return false
    }

    // After a noticeable pause (~0.9s+), an unrelated opening word starts a new utterance.
    if let lastUpdateTime, now > 0, now - lastUpdateTime >= 0.9 {
      return true
    }

    // Sudden shrinkage with unrelated words (e.g. multi-word phrase reset to 1 new word).
    let overlap = sharedWordRatio(previous: prevWords, next: newWords)
    if prevWords.count >= 2, newWords.count < prevWords.count, overlap < 0.4 {
      return true
    }

    // Multi-word sentence completely replaced with zero overlapping tokens.
    if prevWords.count >= 3, overlap == 0 {
      return true
    }

    return false
  }

  private func normalizedWords(_ text: String) -> [String] {
    text
      .lowercased()
      .split { !$0.isLetter && !$0.isNumber }
      .map(String.init)
      .filter { !$0.isEmpty }
  }

  private func sharedWordRatio(previous: [String], next: [String]) -> Double {
    guard !previous.isEmpty, !next.isEmpty else { return 0 }
    let previousSet = Set(previous)
    let sharedCount = next.filter { previousSet.contains($0) }.count
    return Double(sharedCount) / Double(min(previous.count, next.count))
  }
}
