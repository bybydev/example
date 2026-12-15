import Foundation

public enum VoiceInputError: Error, Equatable, Sendable, LocalizedError {
  case microphonePermissionDenied
  case speechRecognitionPermissionDenied
  case speechRecognitionUnavailable
  case unsupportedLocale
  case audioSessionFailed(String)
  case recognitionFailed(String)

  public var isPermissionError: Bool {
    switch self {
    case .microphonePermissionDenied, .speechRecognitionPermissionDenied:
      return true
    case .speechRecognitionUnavailable, .unsupportedLocale, .audioSessionFailed, .recognitionFailed:
      return false
    }
  }

  public var errorDescription: String? {
    switch self {
    case .microphonePermissionDenied:
      return "Microphone access is off. Enable it in Settings to use voice input."
    case .speechRecognitionPermissionDenied:
      return "Speech Recognition access is off. Enable it in Settings to use voice input."
    case .speechRecognitionUnavailable:
      return "Speech recognition isn't available right now."
    case .unsupportedLocale:
      return "Speech recognition isn't supported for your current language."
    case .audioSessionFailed(let message):
      return message.isEmpty ? "Couldn't start the microphone." : message
    case .recognitionFailed(let message):
      return message.isEmpty ? "Voice transcription stopped unexpectedly." : message
    }
  }
}

public enum VoiceInputPhase: Equatable, Sendable {
  case idle
  case requestingPermission
  case preparingModel
  case recording
  case finalizing
  case failed(VoiceInputError)

  public var isActive: Bool {
    switch self {
    case .requestingPermission, .preparingModel, .recording, .finalizing:
      return true
    case .idle, .failed:
      return false
    }
  }

  public var isRecording: Bool {
    self == .recording
  }

  public var isBusy: Bool {
    switch self {
    case .requestingPermission, .preparingModel, .finalizing:
      return true
    case .idle, .recording, .failed:
      return false
    }
  }

  public var failure: VoiceInputError? {
    if case .failed(let error) = self {
      return error
    }
    return nil
  }
}

public enum VoiceInputEvent: Equatable, Sendable {
  case preparingModel
  case started
  case transcript(String)
  case audioLevel(Float)
  case finished(String)
  case failed(VoiceInputError)
}
