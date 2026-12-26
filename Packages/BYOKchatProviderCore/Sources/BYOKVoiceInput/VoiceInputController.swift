import Foundation
import Observation

#if os(iOS)
  import AVFAudio
  import UIKit
#elseif os(macOS)
  import AppKit
#endif

@MainActor
@Observable
public final class VoiceInputController {
  public static let waveformBarCount = 20

  public private(set) var phase: VoiceInputPhase = .idle
  public private(set) var elapsedSeconds: TimeInterval = 0
  public private(set) var audioLevels: [Float] = Array(repeating: 0, count: waveformBarCount)

  /// Soft recording safety cap (default: 5 minutes). When reached, commits spoken text cleanly.
  public var maxRecordingDuration: TimeInterval = 300

  public var isActive: Bool { phase.isActive }
  public var isRecording: Bool { phase.isRecording }
  public var isBusy: Bool { phase.isBusy }
  public var formattedElapsed: String { VoiceDraftMerger.formatElapsed(elapsedSeconds) }
  public var errorMessage: String? { phase.failure?.localizedDescription }
  public var isPermissionError: Bool { phase.failure?.isPermissionError == true }

  @ObservationIgnored private let backend: any VoiceSpeechBackend
  @ObservationIgnored private var streamTask: Task<Void, Never>?
  @ObservationIgnored private var timerTask: Task<Void, Never>?
  @ObservationIgnored private var recordingStartedAt: Date?
  @ObservationIgnored private var draftBeforeRecording = ""
  @ObservationIgnored private var latestTranscript = ""
  @ObservationIgnored private var onDraftChange: (@MainActor (String) -> Void)?
  @ObservationIgnored private var onCommitComplete: (@MainActor (Bool) -> Void)?
  @ObservationIgnored private var sessionToken = UUID()

  #if os(iOS)
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
  #endif

  public init(backend: any VoiceSpeechBackend = AppleSpeechBackend()) {
    self.backend = backend
  }

  public func start(
    currentDraft: String,
    locale: Locale = .current,
    onDraftChange: @escaping @MainActor (String) -> Void,
    onCommitComplete: (@MainActor (Bool) -> Void)? = nil
  ) {
    guard !phase.isActive else { return }

    let token = UUID()
    sessionToken = token
    draftBeforeRecording = currentDraft
    latestTranscript = ""
    self.onDraftChange = onDraftChange
    self.onCommitComplete = onCommitComplete
    elapsedSeconds = 0
    audioLevels = Array(repeating: 0, count: Self.waveformBarCount)
    phase = .requestingPermission

    installInterruptionObserverIfNeeded()

    let events = backend.start(locale: locale)
    streamTask = Task { @MainActor [weak self] in
      for await event in events {
        guard let self, self.sessionToken == token else { return }
        self.handleEvent(event)
      }
      guard let self, self.sessionToken == token else { return }
      if self.phase.isActive {
        self.completeCommit(with: self.latestTranscript)
      }
    }
  }

  public func stopAndCommit() {
    switch phase {
    case .recording:
      phase = .finalizing
      stopTimer()
      Task {
        await backend.finish()
      }
    case .requestingPermission, .preparingModel:
      cancel()
    case .idle, .finalizing, .failed:
      break
    }
  }

  public func cancel() {
    guard phase.isActive else { return }

    let priorDraft = draftBeforeRecording
    let draftCallback = onDraftChange

    invalidateSession()
    phase = .idle
    elapsedSeconds = 0
    audioLevels = Array(repeating: 0, count: Self.waveformBarCount)
    draftCallback?(priorDraft)

    Task {
      await backend.cancel()
    }
  }

  public func handleInterruption() {
    switch phase {
    case .recording:
      stopAndCommit()
    case .requestingPermission, .preparingModel:
      cancel()
    case .idle, .finalizing, .failed:
      break
    }
  }

  public func dismissError() {
    if case .failed = phase {
      phase = .idle
    }
  }

  public static func openPrivacySettings(for error: VoiceInputError? = nil) {
    #if os(iOS)
      guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
      UIApplication.shared.open(url)
    #elseif os(macOS)
      let targetURLString: String
      switch error {
      case .speechRecognitionPermissionDenied:
        targetURLString = "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition"
      case .dictationDisabled:
        targetURLString = "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"
      case .microphonePermissionDenied, .speechRecognitionUnavailable, .unsupportedLocale,
        .audioSessionFailed, .recognitionFailed, .none:
        targetURLString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
      }
      guard let url = URL(string: targetURLString) else { return }
      NSWorkspace.shared.open(url)
    #endif
  }

  // MARK: - Internal Event Handling

  private func handleEvent(_ event: VoiceInputEvent) {
    switch event {
    case .preparingModel:
      phase = .preparingModel

    case .started:
      phase = .recording
      startTimer()

    case .transcript(let text):
      latestTranscript = text
      let merged = VoiceDraftMerger.merge(
        existingDraft: draftBeforeRecording,
        transcript: text
      )
      onDraftChange?(merged)

    case .audioLevel(let level):
      guard phase == .recording else { return }
      let clamped = min(max(level, 0), 1)
      let previous = audioLevels.last ?? 0
      let smoothed = previous * 0.3 + clamped * 0.7
      var next = audioLevels
      if !next.isEmpty {
        next.removeFirst()
      }
      next.append(smoothed)
      audioLevels = next

    case .finished(let finalTranscript):
      let resolved = finalTranscript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        ? latestTranscript
        : finalTranscript
      completeCommit(with: resolved)

    case .failed(let error):
      let preservedTranscript = latestTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
      let draftCallback = onDraftChange
      let priorDraft = draftBeforeRecording
      invalidateSession()
      if preservedTranscript.isEmpty {
        draftCallback?(priorDraft)
      } else {
        draftCallback?(VoiceDraftMerger.merge(existingDraft: priorDraft, transcript: preservedTranscript))
      }
      elapsedSeconds = 0
      audioLevels = Array(repeating: 0, count: Self.waveformBarCount)
      phase = .failed(error)
    }
  }

  private func completeCommit(with transcript: String) {
    let draftCallback = onDraftChange
    let commitCallback = onCommitComplete
    let priorDraft = draftBeforeRecording
    let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
    let didAppendText = !trimmed.isEmpty

    invalidateSession()
    phase = .idle
    elapsedSeconds = 0
    audioLevels = Array(repeating: 0, count: Self.waveformBarCount)

    if didAppendText {
      draftCallback?(VoiceDraftMerger.merge(existingDraft: priorDraft, transcript: trimmed))
    } else {
      draftCallback?(priorDraft)
    }
    commitCallback?(didAppendText)
  }

  private func startTimer() {
    stopTimer()
    let startedAt = Date()
    recordingStartedAt = startedAt
    let token = sessionToken
    timerTask = Task { @MainActor [weak self] in
      while !Task.isCancelled {
        try? await Task.sleep(for: .milliseconds(200))
        guard !Task.isCancelled, let self, self.sessionToken == token, self.phase == .recording else {
          return
        }
        let elapsed = Date().timeIntervalSince(startedAt)
        self.elapsedSeconds = elapsed
        if elapsed >= self.maxRecordingDuration {
          self.stopAndCommit()
          return
        }
      }
    }
  }

  private func stopTimer() {
    timerTask?.cancel()
    timerTask = nil
    recordingStartedAt = nil
  }

  private func invalidateSession() {
    sessionToken = UUID()
    streamTask?.cancel()
    streamTask = nil
    stopTimer()
    removeInterruptionObserverIfNeeded()
    onDraftChange = nil
    onCommitComplete = nil
    draftBeforeRecording = ""
    latestTranscript = ""
  }

  private func installInterruptionObserverIfNeeded() {
    #if os(iOS)
      removeInterruptionObserverIfNeeded()
      interruptionObserver = NotificationCenter.default.addObserver(
        forName: AVAudioSession.interruptionNotification,
        object: nil,
        queue: .main
      ) { [weak self] notification in
        let rawType = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        guard rawType == AVAudioSession.InterruptionType.began.rawValue else { return }
        Task { @MainActor [weak self] in
          self?.handleInterruption()
        }
      }
    #endif
  }

  private func removeInterruptionObserverIfNeeded() {
    #if os(iOS)
      if let observer = interruptionObserver {
        NotificationCenter.default.removeObserver(observer)
        interruptionObserver = nil
      }
    #endif
  }
}
