import BYOKVoiceInput
import Foundation
import Testing

@Suite("Voice draft merger")
struct VoiceDraftMergerTests {
  @Test("Merges transcript onto empty draft while trimming outer whitespace")
  func mergeOntoEmptyDraft() {
    #expect(VoiceDraftMerger.merge(existingDraft: "", transcript: "  hello world \n") == "hello world")
  }

  @Test("Inserts a single space when appending onto existing text without trailing whitespace")
  func mergeAddsSpace() {
    #expect(
      VoiceDraftMerger.merge(existingDraft: "Review this:", transcript: "check for races")
        == "Review this: check for races"
    )
  }

  @Test("Preserves existing trailing spaces or newlines without duplicating whitespace")
  func mergePreservesTrailingWhitespace() {
    #expect(
      VoiceDraftMerger.merge(existingDraft: "Context:\n", transcript: "summarize this")
        == "Context:\nsummarize this"
    )
    #expect(
      VoiceDraftMerger.merge(existingDraft: "Draft ", transcript: "continuation")
        == "Draft continuation"
    )
  }

  @Test("Returns existing draft unchanged when transcript is empty or whitespace")
  func mergeIgnoresEmptyTranscript() {
    #expect(VoiceDraftMerger.merge(existingDraft: "Keep me", transcript: "   \n ") == "Keep me")
  }

  @Test("Combines committed and volatile speech segments cleanly")
  func combineSegments() {
    #expect(VoiceDraftMerger.combineSegments(committed: "", volatile: "hello") == "hello")
    #expect(VoiceDraftMerger.combineSegments(committed: "hello", volatile: "") == "hello")
    #expect(VoiceDraftMerger.combineSegments(committed: "hello", volatile: "world") == "hello world")
    #expect(VoiceDraftMerger.combineSegments(committed: "hello", volatile: ", world") == "hello, world")
  }

  @Test("Formats elapsed seconds as m:ss")
  func formatElapsed() {
    #expect(VoiceDraftMerger.formatElapsed(-3) == "0:00")
    #expect(VoiceDraftMerger.formatElapsed(0) == "0:00")
    #expect(VoiceDraftMerger.formatElapsed(8.9) == "0:08")
    #expect(VoiceDraftMerger.formatElapsed(60) == "1:00")
    #expect(VoiceDraftMerger.formatElapsed(125.4) == "2:05")
  }
}

@Suite("Voice utterance accumulator")
struct VoiceUtteranceAccumulatorTests {
  @Test("Concatenates phrases when recognizer resets after a pause without duplicating live revisions")
  func pauseConcatenationAndLiveRevision() {
    var accumulator = VoiceUtteranceAccumulator()

    #expect(accumulator.ingest(text: "hello", isFinal: false, now: 1.0) == "hello")
    #expect(accumulator.ingest(text: "hello world", isFinal: false, now: 1.3) == "hello world")
    // Live capitalization/punctuation refinement should replace in-place, not duplicate.
    #expect(accumulator.ingest(text: "Hello, world.", isFinal: false, now: 1.5) == "Hello, world.")

    // Pause > 0.9s, then recognizer resets formattedString to a new phrase.
    #expect(accumulator.ingest(text: "How", isFinal: false, now: 3.1) == "Hello, world. How")
    #expect(accumulator.ingest(text: "How are you?", isFinal: true, now: 3.6) == "Hello, world. How are you?")
  }

  @Test("Commits previous phrase when recognizer emits an empty reset between utterances")
  func emptyResetCommitsPriorUtterance() {
    var accumulator = VoiceUtteranceAccumulator()

    #expect(accumulator.ingest(text: "First phrase", isFinal: false, now: 1.0) == "First phrase")
    #expect(accumulator.ingest(text: "", isFinal: false, now: 2.0) == "First phrase")
    #expect(accumulator.ingest(text: "First again", isFinal: false, now: 2.3) == "First phrase First again")
  }

  @Test("Commits previous phrase when segment timestamps jump forward or reset")
  func timestampDiscontinuityCommitsPriorUtterance() {
    var accumulator = VoiceUtteranceAccumulator()

    #expect(
      accumulator.ingest(
        text: "The weather is nice",
        isFinal: false,
        firstSegmentTimestamp: 0.2,
        lastSegmentEndTimestamp: 2.1,
        now: 2.1
      ) == "The weather is nice"
    )
    // New utterance starts at 2.8s (past prior end 2.1s) even if wall-clock gap is short.
    #expect(
      accumulator.ingest(
        text: "Today is sunny",
        isFinal: false,
        firstSegmentTimestamp: 2.8,
        lastSegmentEndTimestamp: 3.9,
        now: 2.6
      ) == "The weather is nice Today is sunny"
    )
    // Timestamp resets back to 0.1s -> treated as another utterance.
    #expect(
      accumulator.ingest(
        text: "Let's go outside",
        isFinal: true,
        firstSegmentTimestamp: 0.1,
        lastSegmentEndTimestamp: 1.2,
        now: 3.0
      ) == "The weather is nice Today is sunny Let's go outside"
    )
  }

  @Test("Concatenates after a pause even when the next sentence starts with the same word")
  func sameOpeningWordAfterPauseConcatenates() {
    var accumulator = VoiceUtteranceAccumulator()

    #expect(accumulator.ingest(text: "I want to check the logs", isFinal: false, now: 1.0) == "I want to check the logs")
    #expect(accumulator.ingest(text: "I", isFinal: false, now: 2.3) == "I want to check the logs I")
    #expect(accumulator.ingest(text: "I also need a summary", isFinal: true, now: 2.9) == "I want to check the logs I also need a summary")
  }

  @Test("Allows rapid single-word live correction without duplicating")
  func rapidSingleWordRevisionDoesNotDuplicate() {
    var accumulator = VoiceUtteranceAccumulator()

    #expect(accumulator.ingest(text: "to", isFinal: false, now: 1.0) == "to")
    #expect(accumulator.ingest(text: "two", isFinal: false, now: 1.2) == "two")
    #expect(accumulator.ingest(text: "two apples", isFinal: true, now: 1.5) == "two apples")
  }
}

private final class MockVoiceSpeechBackend: VoiceSpeechBackend, @unchecked Sendable {
  private let lock = NSLock()
  private var continuation: AsyncStream<VoiceInputEvent>.Continuation?
  private var _finishCallCount = 0
  private var _cancelCallCount = 0

  var finishCallCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return _finishCallCount
  }

  var cancelCallCount: Int {
    lock.lock()
    defer { lock.unlock() }
    return _cancelCallCount
  }

  func start(locale: Locale) -> AsyncStream<VoiceInputEvent> {
    let (stream, continuation) = AsyncStream<VoiceInputEvent>.makeStream()
    let previous: AsyncStream<VoiceInputEvent>.Continuation?
    lock.lock()
    previous = self.continuation
    self.continuation = continuation
    lock.unlock()
    previous?.finish()
    return stream
  }

  func emit(_ event: VoiceInputEvent) {
    lock.lock()
    let current = continuation
    lock.unlock()
    current?.yield(event)
  }

  func endStream() {
    lock.lock()
    let current = continuation
    continuation = nil
    lock.unlock()
    current?.finish()
  }

  func finish() async {
    recordFinish()
  }

  func cancel() async {
    recordCancel()
  }

  private func recordFinish() {
    lock.lock()
    _finishCallCount += 1
    lock.unlock()
  }

  private func recordCancel() {
    lock.lock()
    _cancelCallCount += 1
    let current = continuation
    continuation = nil
    lock.unlock()
    current?.finish()
  }
}

@MainActor
@Suite("Voice input controller")
struct VoiceInputControllerTests {
  @Test("Streams live transcript into existing draft and commits cleanly on stop")
  func liveStreamAndCommit() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = "Check this:"
    var commitResult: Bool?

    controller.start(
      currentDraft: draft,
      onDraftChange: { draft = $0 },
      onCommitComplete: { commitResult = $0 }
    )

    #expect(controller.phase == .requestingPermission)
    #expect(controller.isActive)

    backend.emit(.preparingModel)
    await waitUntil { controller.phase == .preparingModel }
    #expect(controller.phase == .preparingModel)

    backend.emit(.started)
    await waitUntil { controller.phase == .recording }
    #expect(controller.isRecording)

    backend.emit(.audioLevel(0.8))
    backend.emit(.transcript("why does it deadlock"))
    await waitUntil { draft == "Check this: why does it deadlock" }
    #expect(controller.audioLevels.count == VoiceInputController.waveformBarCount)
    #expect((controller.audioLevels.last ?? 0) > 0)

    controller.stopAndCommit()
    #expect(controller.phase == .finalizing)

    backend.emit(.finished("why does it deadlock?"))
    backend.endStream()
    await waitUntil { controller.phase == .idle }
    await waitUntil { backend.finishCallCount == 1 }

    #expect(draft == "Check this: why does it deadlock?")
    #expect(commitResult == true)
    #expect(backend.finishCallCount == 1)
  }

  @Test("Cancel restores pre-recording draft and notifies backend")
  func cancelRestoresPriorDraft() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = "Original text"
    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })

    backend.emit(.started)
    await waitUntil { controller.phase == .recording }

    backend.emit(.transcript("temporary spoken words"))
    await waitUntil { draft == "Original text temporary spoken words" }

    controller.cancel()
    #expect(controller.phase == .idle)
    #expect(draft == "Original text")

    await waitUntil { backend.cancelCallCount == 1 }
    #expect(backend.cancelCallCount == 1)
  }

  @Test("Permission failure surfaces permission state and can be dismissed")
  func permissionFailureAndDismiss() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = "Keep me"
    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })

    backend.emit(.failed(.microphonePermissionDenied))
    backend.endStream()
    await waitUntil { controller.phase == .failed(.microphonePermissionDenied) }

    #expect(controller.isPermissionError)
    #expect(controller.errorMessage != nil)
    #expect(draft == "Keep me")

    controller.dismissError()
    #expect(controller.phase == .idle)
    #expect(controller.errorMessage == nil)
  }

  @Test("Mid-recording error preserves partial spoken transcript")
  func midRecordingErrorPreservesPartialTranscript() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = ""
    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })

    backend.emit(.started)
    await waitUntil { controller.phase == .recording }

    backend.emit(.transcript("partial thought"))
    await waitUntil { draft == "partial thought" }

    backend.emit(.failed(.recognitionFailed("Audio route changed")))
    backend.endStream()
    await waitUntil { controller.phase == .failed(.recognitionFailed("Audio route changed")) }

    #expect(draft == "partial thought")
    #expect(!controller.isPermissionError)
  }

  @Test("Interruption commits when recording and cancels when requesting permission")
  func interruptionBehavior() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = ""
    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })
    controller.handleInterruption()
    #expect(controller.phase == .idle)
    await waitUntil { backend.cancelCallCount == 1 }
    #expect(backend.cancelCallCount == 1)

    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })
    backend.emit(.started)
    await waitUntil { controller.phase == .recording }
    #expect(controller.phase == .recording)

    controller.handleInterruption()
    #expect(controller.phase == .finalizing)
    await waitUntil { backend.finishCallCount == 1 }
    #expect(backend.finishCallCount == 1)
  }

  private func waitUntil(
    maxAttempts: Int = 200,
    condition: @escaping () async -> Bool
  ) async {
    for _ in 0..<maxAttempts {
      if await condition() {
        return
      }
      try? await Task.sleep(for: .milliseconds(10))
    }
  }
}
