import AVFAudio
import Foundation
import Speech

public protocol VoiceSpeechBackend: Sendable {
  func start(locale: Locale) -> AsyncStream<VoiceInputEvent>
  func finish() async
  func cancel() async
}

private protocol ActiveVoiceSession: AnyObject, Sendable {
  func finish() async
  func cancel() async
}

/// On-device Apple Speech backend:
/// - Uses `SpeechAnalyzer` + `SpeechTranscriber` on iOS 26 / macOS 26+ whenever supported for the active locale.
/// - Falls back to `SFSpeechRecognizer` (preferring on-device recognition) on macOS 15 or unsupported locales.
public actor AppleSpeechBackend: VoiceSpeechBackend {
  private var activeSession: (any ActiveVoiceSession)?

  public init() {}

  public nonisolated func start(locale: Locale) -> AsyncStream<VoiceInputEvent> {
    AsyncStream { continuation in
      let task = Task {
        await self.runSession(locale: locale, continuation: continuation)
      }
      continuation.onTermination = { reason in
        if case .cancelled = reason {
          task.cancel()
          Task {
            await self.cancel()
          }
        }
      }
    }
  }

  public func finish() async {
    guard let session = activeSession else { return }
    activeSession = nil
    await session.finish()
  }

  public func cancel() async {
    guard let session = activeSession else { return }
    activeSession = nil
    await session.cancel()
  }

  private func runSession(
    locale: Locale,
    continuation: AsyncStream<VoiceInputEvent>.Continuation
  ) async {
    if let existing = activeSession {
      activeSession = nil
      await existing.cancel()
    }

    guard await Self.ensureMicrophonePermission() else {
      continuation.yield(.failed(.microphonePermissionDenied))
      continuation.finish()
      return
    }

    guard !Task.isCancelled else {
      continuation.finish()
      return
    }

    if #available(iOS 26.0, macOS 26.0, *),
      SpeechTranscriber.isAvailable,
      let supportedLocale = await Self.resolveSpeechTranscriberLocale(for: locale)
    {
      let session = SpeechAnalyzerSession(continuation: continuation)
      activeSession = session
      await session.start(locale: supportedLocale)
      return
    }

    let session = LegacySFSpeechSession(continuation: continuation)
    activeSession = session
    await session.start(locale: locale)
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

  private static func ensureMicrophonePermission() async -> Bool {
    switch AVAudioApplication.shared.recordPermission {
    case .granted:
      return true
    case .denied:
      return false
    case .undetermined:
      return await AVAudioApplication.requestRecordPermission()
    @unknown default:
      return false
    }
  }
}

// MARK: - Audio Session Helper (iOS)

private enum VoiceAudioSessionSupport {
  static func activateForRecording() throws {
    #if os(iOS)
      let session = AVAudioSession.sharedInstance()
      try session.setCategory(
        .playAndRecord,
        mode: .spokenAudio,
        options: [.allowBluetoothHFP, .defaultToSpeaker]
      )
      try session.setActive(true)
    #endif
  }

  static func deactivateAfterRecording() {
    #if os(iOS)
      let session = AVAudioSession.sharedInstance()
      try? session.setActive(false, options: .notifyOthersOnDeactivation)
    #endif
  }
}

// MARK: - Modern SpeechAnalyzer Session (iOS 26 / macOS 26+)

@available(iOS 26.0, macOS 26.0, *)
private final class SpeechAnalyzerTapBridge: @unchecked Sendable {
  private let converter: AVAudioConverter?
  private let targetFormat: AVAudioFormat
  private let inputContinuation: AsyncStream<AnalyzerInput>.Continuation
  private let eventContinuation: AsyncStream<VoiceInputEvent>.Continuation
  private let lock = NSLock()
  private var isStopped = false
  private var lastLevelTimestamp: CFAbsoluteTime = 0

  init(
    converter: AVAudioConverter?,
    targetFormat: AVAudioFormat,
    inputContinuation: AsyncStream<AnalyzerInput>.Continuation,
    eventContinuation: AsyncStream<VoiceInputEvent>.Continuation
  ) {
    self.converter = converter
    self.targetFormat = targetFormat
    self.inputContinuation = inputContinuation
    self.eventContinuation = eventContinuation
  }

  func handle(buffer: AVAudioPCMBuffer) {
    let shouldEmitLevel: Bool
    let now = CFAbsoluteTimeGetCurrent()

    lock.lock()
    if isStopped {
      lock.unlock()
      return
    }
    if now - lastLevelTimestamp >= 0.05 {
      lastLevelTimestamp = now
      shouldEmitLevel = true
    } else {
      shouldEmitLevel = false
    }
    lock.unlock()

    if shouldEmitLevel {
      let level = VoiceDraftMerger.normalizedAudioLevel(from: buffer)
      eventContinuation.yield(.audioLevel(level))
    }

    guard let converted = convertIfNeeded(buffer) else { return }
    inputContinuation.yield(AnalyzerInput(buffer: converted))
  }

  func stop() {
    lock.lock()
    isStopped = true
    lock.unlock()
    inputContinuation.finish()
  }

  private func convertIfNeeded(_ buffer: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
    guard let converter else {
      return buffer
    }
    let sourceFormat = buffer.format
    guard sourceFormat.sampleRate > 0 else { return nil }
    let ratio = targetFormat.sampleRate / sourceFormat.sampleRate
    let estimatedFrames = max(1, AVAudioFrameCount(ceil(Double(buffer.frameLength) * ratio)))
    guard let outputBuffer = AVAudioPCMBuffer(
      pcmFormat: targetFormat,
      frameCapacity: estimatedFrames
    ) else {
      return nil
    }

    var didProvide = false
    var conversionError: NSError?
    let status = converter.convert(to: outputBuffer, error: &conversionError) { _, outStatus in
      if didProvide {
        outStatus.pointee = .noDataNow
        return nil
      }
      didProvide = true
      outStatus.pointee = .haveData
      return buffer
    }

    guard conversionError == nil, status != .error, outputBuffer.frameLength > 0 else {
      return nil
    }
    return outputBuffer
  }
}

@available(iOS 26.0, macOS 26.0, *)
private actor SpeechAnalyzerSession: ActiveVoiceSession {
  private let continuation: AsyncStream<VoiceInputEvent>.Continuation
  private var audioEngine: AVAudioEngine?
  private var tapBridge: SpeechAnalyzerTapBridge?
  private var analyzer: SpeechAnalyzer?
  private var resultsTask: Task<Void, Never>?
  private var latestTranscript = ""
  private var isEnded = false

  init(continuation: AsyncStream<VoiceInputEvent>.Continuation) {
    self.continuation = continuation
  }

  func start(locale: Locale) async {
    do {
      let transcriber = SpeechTranscriber(
        locale: locale,
        transcriptionOptions: [],
        reportingOptions: [.volatileResults],
        attributeOptions: []
      )

      if let installRequest = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
        guard !isEnded else { return }
        continuation.yield(.preparingModel)
        try await installRequest.downloadAndInstall()
      }

      guard !isEnded else { return }

      guard let targetFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
        fail(.speechRecognitionUnavailable)
        return
      }

      try VoiceAudioSessionSupport.activateForRecording()

      let engine = AVAudioEngine()
      let inputNode = engine.inputNode
      let recordingFormat = inputNode.outputFormat(forBus: 0)
      guard recordingFormat.sampleRate > 0, recordingFormat.channelCount > 0 else {
        VoiceAudioSessionSupport.deactivateAfterRecording()
        fail(.audioSessionFailed("No microphone input is currently available."))
        return
      }

      let converter: AVAudioConverter?
      if recordingFormat == targetFormat {
        converter = nil
      } else {
        guard let created = AVAudioConverter(from: recordingFormat, to: targetFormat) else {
          VoiceAudioSessionSupport.deactivateAfterRecording()
          fail(.audioSessionFailed("Couldn't configure microphone audio format."))
          return
        }
        converter = created
      }

      let (inputSequence, inputContinuation) = AsyncStream.makeStream(of: AnalyzerInput.self)
      let bridge = SpeechAnalyzerTapBridge(
        converter: converter,
        targetFormat: targetFormat,
        inputContinuation: inputContinuation,
        eventContinuation: continuation
      )

      inputNode.removeTap(onBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
        bridge.handle(buffer: buffer)
      }

      engine.prepare()
      try engine.start()

      let analyzer = SpeechAnalyzer(modules: [transcriber])
      self.audioEngine = engine
      self.tapBridge = bridge
      self.analyzer = analyzer

      let eventContinuation = continuation
      resultsTask = Task { [weak self] in
        var committed = ""
        var volatile = ""
        do {
          for try await result in transcriber.results {
            let segment = String(result.text.characters)
            if result.isFinal {
              committed = VoiceDraftMerger.combineSegments(committed: committed, volatile: segment)
              volatile = ""
            } else {
              volatile = segment
            }
            let combined = VoiceDraftMerger.combineSegments(committed: committed, volatile: volatile)
            await self?.recordTranscript(combined)
            eventContinuation.yield(.transcript(combined))
          }
        } catch is CancellationError {
          // Normal cancellation path.
        } catch {
          await self?.fail(.recognitionFailed(error.localizedDescription))
        }
      }

      try await analyzer.start(inputSequence: inputSequence)
      guard !isEnded else { return }
      continuation.yield(.started)
    } catch is CancellationError {
      await cancel()
    } catch {
      fail(.audioSessionFailed(error.localizedDescription))
    }
  }

  func finish() async {
    guard !isEnded else { return }
    isEnded = true

    stopAudioCapture()

    if let analyzer {
      try? await analyzer.finalizeAndFinishThroughEndOfInput()
    }

    if let resultsTask {
      let timeoutTask = Task {
        try? await Task.sleep(for: .seconds(1.5))
        resultsTask.cancel()
      }
      await resultsTask.value
      timeoutTask.cancel()
    }

    cleanupAfterStop()
    continuation.yield(.finished(latestTranscript))
    continuation.finish()
  }

  func cancel() async {
    guard !isEnded else { return }
    isEnded = true

    stopAudioCapture()
    resultsTask?.cancel()

    if let analyzer {
      await analyzer.cancelAndFinishNow()
    }

    cleanupAfterStop()
    continuation.finish()
  }

  private func recordTranscript(_ text: String) {
    latestTranscript = text
  }

  private func fail(_ error: VoiceInputError) {
    guard !isEnded else { return }
    isEnded = true
    stopAudioCapture()
    resultsTask?.cancel()
    let activeAnalyzer = analyzer
    cleanupAfterStop()
    if let activeAnalyzer {
      Task {
        await activeAnalyzer.cancelAndFinishNow()
      }
    }
    continuation.yield(.failed(error))
    continuation.finish()
  }

  private func stopAudioCapture() {
    if let engine = audioEngine {
      engine.stop()
      engine.inputNode.removeTap(onBus: 0)
    }
    tapBridge?.stop()
  }

  private func cleanupAfterStop() {
    audioEngine = nil
    tapBridge = nil
    analyzer = nil
    resultsTask = nil
    VoiceAudioSessionSupport.deactivateAfterRecording()
  }
}

// MARK: - Legacy SFSpeechRecognizer Session (macOS 15 & Locale Fallback)

private final class LegacyAudioTapBridge: @unchecked Sendable {
  private let request: SFSpeechAudioBufferRecognitionRequest
  private let eventContinuation: AsyncStream<VoiceInputEvent>.Continuation
  private let lock = NSLock()
  private var isStopped = false
  private var lastLevelTimestamp: CFAbsoluteTime = 0

  init(
    request: SFSpeechAudioBufferRecognitionRequest,
    eventContinuation: AsyncStream<VoiceInputEvent>.Continuation
  ) {
    self.request = request
    self.eventContinuation = eventContinuation
  }

  func handle(buffer: AVAudioPCMBuffer) {
    let shouldEmitLevel: Bool
    let now = CFAbsoluteTimeGetCurrent()

    lock.lock()
    if isStopped {
      lock.unlock()
      return
    }
    if now - lastLevelTimestamp >= 0.05 {
      lastLevelTimestamp = now
      shouldEmitLevel = true
    } else {
      shouldEmitLevel = false
    }
    lock.unlock()

    if shouldEmitLevel {
      let level = VoiceDraftMerger.normalizedAudioLevel(from: buffer)
      eventContinuation.yield(.audioLevel(level))
    }

    request.append(buffer)
  }

  func stop() {
    lock.lock()
    isStopped = true
    lock.unlock()
    request.endAudio()
  }
}

private struct LegacyRecognitionSnapshot: Sendable {
  let text: String?
  let isFinal: Bool
  let firstSegmentTimestamp: TimeInterval?
  let lastSegmentEndTimestamp: TimeInterval?
  let receivedAt: TimeInterval
  let errorMessage: String?
}

private actor LegacySFSpeechSession: ActiveVoiceSession {
  private let continuation: AsyncStream<VoiceInputEvent>.Continuation
  private var audioEngine: AVAudioEngine?
  private var tapBridge: LegacyAudioTapBridge?
  private var recognitionTask: SFSpeechRecognitionTask?
  private var callbackContinuation: AsyncStream<LegacyRecognitionSnapshot>.Continuation?
  private var callbackTask: Task<Void, Never>?
  private var finalDrainContinuation: CheckedContinuation<Void, Never>?
  private var accumulator = VoiceUtteranceAccumulator()
  private var isFinishing = false
  private var isEnded = false

  init(continuation: AsyncStream<VoiceInputEvent>.Continuation) {
    self.continuation = continuation
  }

  func start(locale: Locale) async {
    let authorized = await Self.ensureSpeechPermission()
    guard authorized else {
      fail(.speechRecognitionPermissionDenied)
      return
    }
    guard !isEnded else { return }

    guard let recognizer = SFSpeechRecognizer(locale: locale) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US")) else {
      fail(.unsupportedLocale)
      return
    }
    guard recognizer.isAvailable else {
      fail(.speechRecognitionUnavailable)
      return
    }

    do {
      try VoiceAudioSessionSupport.activateForRecording()

      let request = SFSpeechAudioBufferRecognitionRequest()
      request.shouldReportPartialResults = true
      request.addsPunctuation = true
      request.taskHint = .dictation
      if recognizer.supportsOnDeviceRecognition {
        request.requiresOnDeviceRecognition = true
      }

      let engine = AVAudioEngine()
      let inputNode = engine.inputNode
      let recordingFormat = inputNode.outputFormat(forBus: 0)
      guard recordingFormat.sampleRate > 0, recordingFormat.channelCount > 0 else {
        VoiceAudioSessionSupport.deactivateAfterRecording()
        fail(.audioSessionFailed("No microphone input is currently available."))
        return
      }

      let bridge = LegacyAudioTapBridge(request: request, eventContinuation: continuation)
      inputNode.removeTap(onBus: 0)
      inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
        bridge.handle(buffer: buffer)
      }

      engine.prepare()
      try engine.start()

      self.audioEngine = engine
      self.tapBridge = bridge

      let (callbackStream, callbackContinuation) = AsyncStream.makeStream(
        of: LegacyRecognitionSnapshot.self
      )
      self.callbackContinuation = callbackContinuation
      self.callbackTask = Task { [weak self] in
        for await snapshot in callbackStream {
          await self?.handleRecognitionCallback(snapshot)
        }
      }

      self.recognitionTask = recognizer.recognitionTask(with: request) { result, error in
        let segments = result?.bestTranscription.segments ?? []
        let snapshot = LegacyRecognitionSnapshot(
          text: result?.bestTranscription.formattedString,
          isFinal: result?.isFinal ?? false,
          firstSegmentTimestamp: segments.first?.timestamp,
          lastSegmentEndTimestamp: segments.last.map { $0.timestamp + $0.duration },
          receivedAt: CFAbsoluteTimeGetCurrent(),
          errorMessage: error?.localizedDescription
        )
        callbackContinuation.yield(snapshot)
      }

      continuation.yield(.started)
    } catch {
      fail(.audioSessionFailed(error.localizedDescription))
    }
  }

  func finish() async {
    guard !isEnded, !isFinishing else { return }
    isFinishing = true

    stopAudioCapture()

    await withCheckedContinuation { (drainContinuation: CheckedContinuation<Void, Never>) in
      self.finalDrainContinuation = drainContinuation
      Task { [weak self] in
        try? await Task.sleep(for: .seconds(1.2))
        await self?.resumeDrainIfNeeded()
      }
    }

    guard !isEnded else { return }
    isEnded = true
    recognitionTask?.cancel()
    let finalTranscript = accumulator.fullTranscript
    cleanupAfterStop()
    continuation.yield(.finished(finalTranscript))
    continuation.finish()
  }

  func cancel() async {
    guard !isEnded else { return }
    isEnded = true
    stopAudioCapture()
    recognitionTask?.cancel()
    resumeDrainIfNeeded()
    cleanupAfterStop()
    continuation.finish()
  }

  private func handleRecognitionCallback(_ snapshot: LegacyRecognitionSnapshot) {
    guard !isEnded else { return }

    if let text = snapshot.text {
      let combined = accumulator.ingest(
        text: text,
        isFinal: snapshot.isFinal,
        firstSegmentTimestamp: snapshot.firstSegmentTimestamp,
        lastSegmentEndTimestamp: snapshot.lastSegmentEndTimestamp,
        now: snapshot.receivedAt
      )
      continuation.yield(.transcript(combined))
    }

    if snapshot.isFinal {
      if isFinishing {
        resumeDrainIfNeeded()
      } else {
        isEnded = true
        stopAudioCapture()
        let finalTranscript = accumulator.fullTranscript
        cleanupAfterStop()
        continuation.yield(.finished(finalTranscript))
        continuation.finish()
      }
      return
    }

    if let errorMessage = snapshot.errorMessage {
      if isFinishing {
        resumeDrainIfNeeded()
      } else {
        fail(Self.mapRecognitionError(errorMessage))
      }
    }
  }

  private static func mapRecognitionError(_ message: String) -> VoiceInputError {
    let lowered = message.lowercased()
    if lowered.contains("siri and dictation are disabled") || lowered.contains("dictation is disabled") {
      return .dictationDisabled
    }
    return .recognitionFailed(message)
  }

  private func resumeDrainIfNeeded() {
    if let drain = finalDrainContinuation {
      finalDrainContinuation = nil
      drain.resume()
    }
  }

  private func fail(_ error: VoiceInputError) {
    guard !isEnded else { return }
    isEnded = true
    stopAudioCapture()
    recognitionTask?.cancel()
    resumeDrainIfNeeded()
    cleanupAfterStop()
    continuation.yield(.failed(error))
    continuation.finish()
  }

  private func stopAudioCapture() {
    if let engine = audioEngine {
      engine.stop()
      engine.inputNode.removeTap(onBus: 0)
    }
    tapBridge?.stop()
  }

  private func cleanupAfterStop() {
    callbackContinuation?.finish()
    callbackContinuation = nil
    callbackTask?.cancel()
    callbackTask = nil
    audioEngine = nil
    tapBridge = nil
    recognitionTask = nil
    VoiceAudioSessionSupport.deactivateAfterRecording()
  }

  private static func ensureSpeechPermission() async -> Bool {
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
}
