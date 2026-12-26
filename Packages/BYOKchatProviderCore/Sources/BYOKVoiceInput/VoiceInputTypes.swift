import Foundation

public enum VoiceInputError: Error, Equatable, Sendable, LocalizedError {
  case microphonePermissionDenied
  case speechRecognitionPermissionDenied
  case dictationDisabled
  case speechRecognitionUnavailable
  case unsupportedLocale
  case audioSessionFailed(String)
  case recognitionFailed(String)

  public var isPermissionError: Bool {
    switch self {
    case .microphonePermissionDenied, .speechRecognitionPermissionDenied, .dictationDisabled:
      return true
    case .speechRecognitionUnavailable, .unsupportedLocale, .audioSessionFailed, .recognitionFailed:
      return false
    }
  }

  public var alertTitle: String {
    switch self {
    case .microphonePermissionDenied:
      return "Microphone Access Needed"
    case .speechRecognitionPermissionDenied:
      return "Speech Recognition Needed"
    case .dictationDisabled:
      return "Dictation Is Disabled"
    case .speechRecognitionUnavailable, .unsupportedLocale, .audioSessionFailed, .recognitionFailed:
      return "Voice Input Unavailable"
    }
  }

  public var errorDescription: String? {
    switch self {
    case .microphonePermissionDenied:
      #if os(macOS)
        return "Microphone access is off. Enable BYOK Chat in System Settings → Privacy & Security → Microphone."
      #else
        return "Microphone access is off. Enable it in Settings to use voice input."
      #endif
    case .speechRecognitionPermissionDenied:
      #if os(macOS)
        return "Speech Recognition access is off. Enable BYOK Chat in System Settings → Privacy & Security → Speech Recognition."
      #else
        return "Speech Recognition access is off. Enable it in Settings to use voice input."
      #endif
    case .dictationDisabled:
      #if os(macOS)
        return "Dictation is off. Turn on Dictation in System Settings → Keyboard."
      #else
        return "Dictation is off. Turn on Enable Dictation in Settings → General → Keyboard."
      #endif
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
