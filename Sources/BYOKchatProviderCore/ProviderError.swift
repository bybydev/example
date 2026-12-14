import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum ProviderTransportFailureReason: String, Sendable, Equatable, CaseIterable {
  case timedOut = "timed_out"
  case offline
  case dnsFailed = "dns_failed"
  case cannotConnect = "cannot_connect"
  case connectionLost = "connection_lost"
  case tlsFailed = "tls_failed"
  case badURL = "bad_url"
  case redirectFailed = "redirect_failed"
  case cancelled
  case keychain
  case other

  public init(urlErrorCode code: URLError.Code) {
    switch code {
    case .timedOut:
      self = .timedOut
    case .notConnectedToInternet:
      self = .offline
    case .cannotFindHost, .dnsLookupFailed:
      self = .dnsFailed
    case .cannotConnectToHost:
      self = .cannotConnect
    case .networkConnectionLost:
      self = .connectionLost
    case .secureConnectionFailed,
      .serverCertificateHasBadDate,
      .serverCertificateUntrusted,
      .serverCertificateHasUnknownRoot,
      .serverCertificateNotYetValid,
      .clientCertificateRejected,
      .clientCertificateRequired:
      self = .tlsFailed
    case .badURL, .unsupportedURL:
      self = .badURL
    case .httpTooManyRedirects, .redirectToNonExistentLocation:
      self = .redirectFailed
    case .cancelled:
      self = .cancelled
    default:
      #if canImport(Darwin)
        if code == .dataNotAllowed || code == .internationalRoamingOff {
          self = .offline
          return
        }
        if code == .appTransportSecurityRequiresSecureConnection {
          self = .tlsFailed
          return
        }
      #endif
      self = .other
    }
  }

  public init(error: Error) {
    if error is CancellationError {
      self = .cancelled
    } else if let urlError = error as? URLError {
      self.init(urlErrorCode: urlError.code)
    } else {
      let nsError = error as NSError
      if nsError.domain == NSURLErrorDomain {
        self.init(urlErrorCode: URLError.Code(rawValue: nsError.code))
      } else {
        self = .other
      }
    }
  }
}

public enum ProviderError: Error, LocalizedError, Sendable, Equatable {
  case invalidDefinition(String)
  case duplicateProvider(ProviderID)
  case providerNotFound(ProviderID)
  case accountNotFound(ProviderAccountID)
  case duplicateAccount(ProviderAccountID)
  case unsupportedAPIFamily(String)
  case invalidBaseURL
  case invalidModel
  case invalidMessages
  case missingCredential(ProviderID)
  case unsafeHeader(String)
  case authenticationFailed
  case permissionDenied
  case insufficientCredits
  case starterQuotaExhausted
  case starterUnavailable(String)
  case rateLimited(retryAfter: String?)
  case modelUnavailable
  case invalidEndpoint
  case invalidRequest(String)
  case provider(status: Int, message: String)
  case midStreamProvider(code: String?, message: String)
  case transport(
    message: String,
    completionUnknown: Bool,
    reason: ProviderTransportFailureReason? = nil
  )
  case invalidResponse
  case emptyOutput
  case prematureStreamEnd
  case contextWindowExceeded(estimatedInputTokens: Int, limit: Int)
  case workspaceVersionUnsupported(Int)
  case conversationVersionUnsupported(Int)
  case libraryVersionUnsupported(Int)
  case backupVersionUnsupported(Int)
  case conversationNotFound(ConversationID)
  case conversationBusy(ConversationID)
  case chatMessageNotFound(ChatMessageID)
  case uncertainCompletionConfirmationRequired
  case importConflict(String)
  case credentialCleanupFailed([ProviderAccountID])

  public var errorDescription: String? {
    switch self {
    case .invalidDefinition(let message): message
    case .duplicateProvider(let id): "Duplicate provider ID: \(id.rawValue)"
    case .providerNotFound(let id): "Provider not found: \(id.rawValue)"
    case .accountNotFound(let id): "Provider account not found: \(id.rawValue)"
    case .duplicateAccount(let id): "Duplicate provider account: \(id.rawValue)"
    case .unsupportedAPIFamily(let family): "Unsupported API family: \(family)"
    case .invalidBaseURL: "The provider base URL is invalid."
    case .invalidModel: "A model ID is required."
    case .invalidMessages: "At least one non-empty message is required."
    case .missingCredential: "An API key is required for this provider account."
    case .unsafeHeader(let name): "The custom header \(name) is not allowed."
    case .authenticationFailed: "The provider rejected the API key."
    case .permissionDenied: "The provider denied this request."
    case .insufficientCredits: "The provider account has insufficient credit or quota."
    case .starterQuotaExhausted:
      "You've used all your free Starter Preview messages. Add your own API key to continue chatting."
    case .starterUnavailable(let message): message
    case .rateLimited: "The provider rate limited this request."
    case .modelUnavailable: "The selected model is unavailable."
    case .invalidEndpoint: "The provider endpoint could not be found."
    case .invalidRequest(let message): message
    case .provider(_, let message): message
    case .midStreamProvider(_, let message): message
    case .transport(let message, _, _): message
    case .invalidResponse: "The provider returned an invalid response."
    case .emptyOutput: "The provider returned an empty response."
    case .prematureStreamEnd: "The provider stream ended before completion."
    case .contextWindowExceeded(let estimated, let limit):
      "The current prompt needs about \(estimated) input tokens, but only \(limit) input tokens are available under this model’s context budget after estimation headroom. Shorten the system prompt or latest message, or remove large attachments or tools. For models with a combined input/output window, lowering the maximum output tokens can also free input capacity."
    case .workspaceVersionUnsupported(let version):
      "Provider workspace version \(version) is unsupported."
    case .conversationVersionUnsupported(let version):
      "Conversation workspace version \(version) is unsupported."
    case .libraryVersionUnsupported(let version):
      "Library workspace version \(version) is unsupported."
    case .backupVersionUnsupported(let version):
      "BYOKchat backup version \(version) is unsupported."
    case .conversationNotFound(let id): "Conversation not found: \(id.rawValue)"
    case .conversationBusy: "This conversation is already generating a response."
    case .chatMessageNotFound(let id): "Chat message not found: \(id.rawValue)"
    case .uncertainCompletionConfirmationRequired:
      "The previous request may have completed. Confirm before regenerating to avoid a duplicate charge."
    case .importConflict(let message): message
    case .credentialCleanupFailed(let accountIDs):
      "The configuration change was saved, but Keychain cleanup failed for: \(accountIDs.map(\.rawValue).sorted().joined(separator: ", ")). The cleanup can be retried safely."
    }
  }
}
