import Foundation
import Testing

@testable import BYOKchatProviderCore

@Test func analyticsClassifierSeparatesExpectedExternalNoiseFromAppBugs() {
  let auth = BYOKAnalyticsErrorClassifier.classify(ProviderError.authenticationFailed)
  #expect(auth == .init(reason: "auth_401", severity: .warning))

  let rateLimited = BYOKAnalyticsErrorClassifier.classify(ProviderError.rateLimited(retryAfter: "30"))
  #expect(rateLimited == .init(reason: "rate_limit_429", severity: .warning))

  let credits = BYOKAnalyticsErrorClassifier.classify(ProviderError.insufficientCredits)
  #expect(credits == .init(reason: "insufficient_credits", severity: .warning))

  let contextExceeded = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.contextWindowExceeded(estimatedInputTokens: 250_000, limit: 200_000)
  )
  #expect(contextExceeded == .init(reason: "context_exceeded", severity: .warning))

  let http400 = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.provider(status: 400, message: "secret user prompt echoed here")
  )
  #expect(http400 == .init(reason: "http_400", severity: .error))

  let http503 = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.provider(status: 503, message: "Upstream unavailable")
  )
  #expect(http503 == .init(reason: "http_503", severity: .warning))

  let emptyOutput = BYOKAnalyticsErrorClassifier.classify(ProviderError.emptyOutput)
  #expect(emptyOutput == .init(reason: "empty_output", severity: .error))

  let invalidResponse = BYOKAnalyticsErrorClassifier.classify(ProviderError.invalidResponse)
  #expect(invalidResponse == .init(reason: "invalid_response", severity: .error))

  let premature = BYOKAnalyticsErrorClassifier.classify(ProviderError.prematureStreamEnd)
  #expect(premature == .init(reason: "premature_stream_end", severity: .error))
}

@Test func analyticsClassifierPreservesTransportAndKeychainReasons() {
  let timeout = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.transport(message: "Timed out", completionUnknown: true, reason: .timedOut)
  )
  #expect(timeout == .init(reason: "transport_timeout", severity: .warning))

  let offline = BYOKAnalyticsErrorClassifier.classify(URLError(.notConnectedToInternet))
  #expect(offline == .init(reason: "transport_offline", severity: .warning))

  let tls = BYOKAnalyticsErrorClassifier.classify(URLError(.serverCertificateUntrusted))
  #expect(tls == .init(reason: "transport_tls", severity: .warning))

  let keychain = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.transport(
      message: "Keychain insert failed with status -25308.",
      completionUnknown: false,
      reason: .keychain
    )
  )
  #expect(keychain == .init(reason: "keychain_status_25308", severity: .error))
}

@Test func analyticsClassifierHandlesMidStreamAndSystemErrors() {
  let refusal = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.midStreamProvider(code: "refusal", message: "Refused")
  )
  #expect(refusal == .init(reason: "mid_stream_refusal", severity: .warning))

  let overloaded = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.midStreamProvider(code: "overloaded_error", message: "Busy")
  )
  #expect(overloaded == .init(reason: "mid_stream_overloaded", severity: .warning))

  let invalidReq = BYOKAnalyticsErrorClassifier.classify(
    ProviderError.midStreamProvider(code: "invalid_request_error", message: "Bad field")
  )
  #expect(invalidReq == .init(reason: "mid_stream_invalid_request", severity: .error))

  let decodeCorrupted = BYOKAnalyticsErrorClassifier.classify(
    DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "private payload"))
  )
  #expect(decodeCorrupted == .init(reason: "decode_corrupted", severity: .error))

  let diskFull = BYOKAnalyticsErrorClassifier.classify(CocoaError(.fileWriteOutOfSpace))
  #expect(diskFull == .init(reason: "disk_full", severity: .warning))

  let missingFile = BYOKAnalyticsErrorClassifier.classify(CocoaError(.fileReadNoSuchFile))
  #expect(missingFile == .init(reason: "file_missing", severity: .error))

  let mcpUnsupported = BYOKAnalyticsErrorClassifier.classify(MCPError.unsupportedProtocol(["2024-11-05"]))
  #expect(mcpUnsupported == .init(reason: "unsupported_protocol", severity: .warning))

  let mcpHTTP = BYOKAnalyticsErrorClassifier.classify(MCPError.transport("MCP server returned HTTP 502."))
  #expect(mcpHTTP == .init(reason: "http_502", severity: .warning))

  let migration = BYOKAnalyticsErrorClassifier.classify(
    BYOKStorageMigrationError.newerVersion(store: "conversations", stored: 9, supported: 4)
  )
  #expect(migration == .init(reason: "schema_newer", severity: .warning))
}

@Test func analyticsClassifierParsesPersistedChatErrorCodes() {
  let http400 = BYOKAnalyticsErrorClassifier.classify(
    persistedChatErrorCode: String(describing: ProviderError.provider(status: 400, message: "bad"))
  )
  #expect(http400 == .init(reason: "http_400", severity: .error))

  let timeout = BYOKAnalyticsErrorClassifier.classify(
    persistedChatErrorCode: String(
      describing: ProviderError.transport(
        message: "timed out",
        completionUnknown: true,
        reason: .timedOut
      )
    )
  )
  #expect(timeout == .init(reason: "transport_timeout", severity: .warning))

  let midStream = BYOKAnalyticsErrorClassifier.classify(
    persistedChatErrorCode: String(
      describing: ProviderError.midStreamProvider(code: "overloaded_error", message: "busy")
    )
  )
  #expect(midStream == .init(reason: "mid_stream_overloaded", severity: .warning))

  let rateLimit = BYOKAnalyticsErrorClassifier.classify(
    persistedChatErrorCode: String(describing: ProviderError.rateLimited(retryAfter: nil))
  )
  #expect(rateLimit == .init(reason: "rate_limit_429", severity: .warning))
}

@Test func analyticsClassifierBuildsSnakeCaseReportsWithProviderComponents() {
  let report = BYOKAnalyticsErrorClassifier.report(
    operation: "chat",
    component: BYOKAnalyticsErrorClassifier.providerComponent(
      prefix: "chat",
      providerKind: .anthropic
    ),
    error: ProviderError.provider(status: 400, message: "Bad request")
  )
  #expect(report.component == "chat_anthropic")
  #expect(report.code == "chat_http_400")
  #expect(report.severity == .error)

  let fatalStartup = BYOKAnalyticsErrorClassifier.report(
    operation: "startup_chats",
    component: "startup",
    error: DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "bad")),
    severityOverride: .fatal
  )
  #expect(fatalStartup.component == "startup")
  #expect(fatalStartup.code == "startup_chats_decode_corrupted")
  #expect(fatalStartup.severity == .fatal)
}

@Test func productAnalyticsReportEnforcesTokenLimitsAndSuppressesUserValidationNoise() {
  #expect(
    BYOKAnalyticsErrorClassifier.productAnalyticsReport(
      operation: "chat",
      component: "chat_openai",
      error: CancellationError()
    ) == nil
  )
  #expect(
    BYOKAnalyticsErrorClassifier.productAnalyticsReport(
      operation: "project_file_import",
      component: "projects",
      error: ProjectWorkspaceError.tooManyFiles
    ) == nil
  )
  #expect(
    BYOKAnalyticsErrorClassifier.productAnalyticsReport(
      operation: "attach_file",
      component: "attachments",
      error: ProviderError.invalidRequest("A message can include at most 8 attachments.")
    ) == nil
  )

  let longReport = BYOKAnalyticsErrorClassifier.productAnalyticsReport(
    operation: "very_long_operation_name_for_analytics_testing",
    component: "123_invalid_leading_digit",
    error: DecodingError.dataCorrupted(.init(codingPath: [], debugDescription: "bad"))
  )
  #expect(longReport != nil)
  if let longReport {
    #expect(longReport.code.count <= 48)
    #expect(longReport.code.hasSuffix("decode_corrupted"))
    #expect(longReport.code.first?.isLowercase == true)
    #expect(longReport.component.count <= 48)
    #expect(longReport.component.first?.isLowercase == true)
  }
}
