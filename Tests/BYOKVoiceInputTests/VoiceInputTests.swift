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

private actor MockVoiceSpeechBackend: VoiceSpeechBackend {
  private var continuation: AsyncStream<VoiceInputEvent>.Continuation?
  private var pendingEvents: [VoiceInputEvent] = []
  private var pendingEnd = false
  private(set) var finishCallCount = 0
  private(set) var cancelCallCount = 0

  nonisolated func start(locale: Locale) -> AsyncStream<VoiceInputEvent> {
    AsyncStream { continuation in
      Task {
        await self.store(continuation)
      }
    }
  }

  private func store(_ continuation: AsyncStream<VoiceInputEvent>.Continuation) {
    self.continuation = continuation
    for event in pendingEvents {
      continuation.yield(event)
    }
    pendingEvents.removeAll()
    if pendingEnd {
      pendingEnd = false
      continuation.finish()
      self.continuation = nil
    }
  }

  func emit(_ event: VoiceInputEvent) {
    if let continuation {
      continuation.yield(event)
    } else {
      pendingEvents.append(event)
    }
  }

  func endStream() {
    if let continuation {
      continuation.finish()
      self.continuation = nil
    } else {
      pendingEnd = true
    }
  }

  func finish() async {
    finishCallCount += 1
  }

  func cancel() async {
    cancelCallCount += 1
    pendingEvents.removeAll()
    pendingEnd = false
    continuation?.finish()
    continuation = nil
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

    await backend.emit(.preparingModel)
    await waitUntil { controller.phase == .preparingModel }
    #expect(controller.phase == .preparingModel)

    await backend.emit(.started)
    await waitUntil { controller.phase == .recording }
    #expect(controller.isRecording)

    await backend.emit(.audioLevel(0.8))
    await backend.emit(.transcript("why does it deadlock"))
    await waitUntil { draft == "Check this: why does it deadlock" }
    #expect(controller.audioLevels.count == VoiceInputController.waveformBarCount)
    #expect((controller.audioLevels.last ?? 0) > 0)

    controller.stopAndCommit()
    #expect(controller.phase == .finalizing)

    await backend.emit(.finished("why does it deadlock?"))
    await backend.endStream()
    await waitUntil { controller.phase == .idle }

    #expect(draft == "Check this: why does it deadlock?")
    #expect(commitResult == true)
    #expect(await backend.finishCallCount == 1)
  }

  @Test("Cancel restores pre-recording draft and notifies backend")
  func cancelRestoresPriorDraft() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = "Original text"
    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })

    await backend.emit(.started)
    await waitUntil { controller.phase == .recording }

    await backend.emit(.transcript("temporary spoken words"))
    await waitUntil { draft == "Original text temporary spoken words" }

    controller.cancel()
    #expect(controller.phase == .idle)
    #expect(draft == "Original text")

    await waitUntil { await backend.cancelCallCount == 1 }
  }

  @Test("Permission failure surfaces permission state and can be dismissed")
  func permissionFailureAndDismiss() async {
    let backend = MockVoiceSpeechBackend()
    let controller = VoiceInputController(backend: backend)

    var draft = "Keep me"
    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })

    await backend.emit(.failed(.microphonePermissionDenied))
    await backend.endStream()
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

    await backend.emit(.started)
    await waitUntil { controller.phase == .recording }

    await backend.emit(.transcript("partial thought"))
    await waitUntil { draft == "partial thought" }

    await backend.emit(.failed(.recognitionFailed("Audio route changed")))
    await backend.endStream()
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
    await waitUntil { await backend.cancelCallCount == 1 }

    controller.start(currentDraft: draft, onDraftChange: { draft = $0 })
    await backend.emit(.started)
    await waitUntil { controller.phase == .recording }

    controller.handleInterruption()
    #expect(controller.phase == .finalizing)
    await waitUntil { await backend.finishCallCount == 1 }
  }

  private func waitUntil(
    maxAttempts: Int = 50,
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
