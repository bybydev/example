import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

public enum BYOKAnalyticsErrorSeverity: String, Sendable, Equatable, CaseIterable {
  case warning
  case error
  case fatal
}

public struct BYOKAnalyticsErrorClassification: Sendable, Equatable {
  public let reason: String
  public let severity: BYOKAnalyticsErrorSeverity

  public init(reason: String, severity: BYOKAnalyticsErrorSeverity) {
    self.reason = reason
    self.severity = severity
  }
}

public struct BYOKAnalyticsErrorReport: Sendable, Equatable {
  public let code: String
  public let component: String
  public let severity: BYOKAnalyticsErrorSeverity

  public init(
    code: String,
    component: String,
    severity: BYOKAnalyticsErrorSeverity
  ) {
    self.code = code
    self.component = component
    self.severity = severity
  }
}

/// Shared, privacy-safe classifier converting typed runtime/storage/system errors
/// into low-cardinality snake_case error codes, components, and bug-vs-noise severities
/// for both iOS and macOS analytics.
public enum BYOKAnalyticsErrorClassifier: Sendable {
  /// Matches `AppAnalyticsClient.Limits.maxErrorTokenLength` in AppFoundation / MacAppFoundation.
  public static let maximumSlugLength = 48

  private static let suppressedProductAnalyticsReasons: Set<String> = [
    "cancelled",
    "validation_limit",
    "capacity_limit",
    "invalid_header",
    "conversation_busy",
    "uncertain_completion",
    "attachment_limit",
    "file_limit",
  ]

  public static func providerComponent(prefix: String, providerKind: ProviderKind) -> String {
    let dim = BYOKProductAnalyticsDimension(providerKind: providerKind).rawValue
    return composeSlug(prefix, dim)
  }

  public static func providerComponent(prefix: String, providerID: ProviderID?) -> String {
    let dim = BYOKProductAnalyticsDimension.provider(providerID).rawValue
    return composeSlug(prefix, dim)
  }

  public static func productAnalyticsReport(
    operation: String,
    component: String,
    error: Error,
    severityOverride: BYOKAnalyticsErrorSeverity? = nil
  ) -> BYOKAnalyticsErrorReport? {
    let classified = classify(error)
    guard severityOverride == .fatal || !suppressedProductAnalyticsReasons.contains(classified.reason) else {
      return nil
    }
    return BYOKAnalyticsErrorReport(
      code: composeSlug(operation, classified.reason),
      component: sanitizeSlug(component),
      severity: severityOverride ?? classified.severity
    )
  }

  public static func productAnalyticsReport(
    operation: String,
    component: String,
    persistedChatErrorCode: String?,
    severityOverride: BYOKAnalyticsErrorSeverity? = nil
  ) -> BYOKAnalyticsErrorReport? {
    let classified = classify(persistedChatErrorCode: persistedChatErrorCode)
    guard severityOverride == .fatal || !suppressedProductAnalyticsReasons.contains(classified.reason) else {
      return nil
    }
    return BYOKAnalyticsErrorReport(
      code: composeSlug(operation, classified.reason),
      component: sanitizeSlug(component),
      severity: severityOverride ?? classified.severity
    )
  }

  public static func report(
    operation: String,
    component: String,
    error: Error,
    severityOverride: BYOKAnalyticsErrorSeverity? = nil
  ) -> BYOKAnalyticsErrorReport {
    let classified = classify(error)
    return BYOKAnalyticsErrorReport(
      code: composeSlug(operation, classified.reason),
      component: sanitizeSlug(component),
      severity: severityOverride ?? classified.severity
    )
  }

  public static func report(
    operation: String,
    component: String,
    persistedChatErrorCode: String?,
    severityOverride: BYOKAnalyticsErrorSeverity? = nil
  ) -> BYOKAnalyticsErrorReport {
    let classified = classify(persistedChatErrorCode: persistedChatErrorCode)
    return BYOKAnalyticsErrorReport(
      code: composeSlug(operation, classified.reason),
      component: sanitizeSlug(component),
      severity: severityOverride ?? classified.severity
    )
  }

  public static func report(
    operation: String,
    component: String,
    reason: String,
    severity: BYOKAnalyticsErrorSeverity
  ) -> BYOKAnalyticsErrorReport {
    BYOKAnalyticsErrorReport(
      code: composeSlug(operation, reason),
      component: sanitizeSlug(component),
      severity: severity
    )
  }

  public static func classify(_ error: Error) -> BYOKAnalyticsErrorClassification {
    if error is CancellationError {
      return .init(reason: "cancelled", severity: .warning)
    }

    if let error = error as? ProviderError {
      return classify(providerError: error)
    }
    if let error = error as? MCPError {
      return classify(mcpError: error)
    }
    if let error = error as? BYOKStorageMigrationError {
      return classify(migrationError: error)
    }
    if let error = error as? ProjectWorkspaceError {
      return classify(projectError: error)
    }
    if error is LibraryCapacityError {
      return .init(reason: "capacity_limit", severity: .warning)
    }
    if error is HTTPHeaderValidationError {
      return .init(reason: "invalid_header", severity: .warning)
    }
    if let error = error as? ModelCatalogError {
      return classify(catalogError: error)
    }
    if let error = error as? ConversationSearchIndexError {
      return classify(searchIndexError: error)
    }
    if let error = error as? TelemetryStoreError {
      return classify(telemetryStoreError: error)
    }
    if let error = error as? URLError {
      return classify(transportReason: ProviderTransportFailureReason(urlErrorCode: error.code))
    }
    if let error = error as? DecodingError {
      return classify(decodingError: error)
    }
    if error is EncodingError {
      return .init(reason: "encode_failed", severity: .error)
    }
    if let error = error as? CocoaError {
      return classify(cocoaError: error)
    }
    if let error = error as? POSIXError {
      return classify(posixError: error)
    }

    return classify(nsError: error as NSError)
  }

  /// Fallback classifier for persisted `ChatMessage.errorCode` strings when a stream
  /// terminates with `.failed(message)` without throwing a typed Swift `Error`.
  public static func classify(persistedChatErrorCode raw: String?) -> BYOKAnalyticsErrorClassification {
    guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
      return .init(reason: "unknown", severity: .error)
    }

    if raw == "cancelled" {
      return .init(reason: "cancelled", severity: .warning)
    }
    if raw == "interrupted" {
      return .init(reason: "interrupted", severity: .warning)
    }
    if raw == "authenticationFailed" {
      return .init(reason: "auth_401", severity: .warning)
    }
    if raw == "permissionDenied" {
      return .init(reason: "permission_403", severity: .warning)
    }
    if raw == "insufficientCredits" {
      return .init(reason: "insufficient_credits", severity: .warning)
    }
    if raw.hasPrefix("rateLimited(") || raw == "rateLimited" {
      return .init(reason: "rate_limit_429", severity: .warning)
    }
    if raw == "modelUnavailable" {
      return .init(reason: "model_unavailable", severity: .warning)
    }
    if raw == "invalidEndpoint" {
      return .init(reason: "http_404", severity: .warning)
    }
    if raw == "invalidResponse" {
      return .init(reason: "invalid_response", severity: .error)
    }
    if raw == "emptyOutput" {
      return .init(reason: "empty_output", severity: .error)
    }
    if raw == "prematureStreamEnd" {
      return .init(reason: "premature_stream_end", severity: .error)
    }
    if raw.hasPrefix("contextWindowExceeded(") {
      return .init(reason: "context_exceeded", severity: .warning)
    }
    if raw.hasPrefix("missingCredential(") {
      return .init(reason: "missing_credential", severity: .warning)
    }
    if raw == "invalidBaseURL" {
      return .init(reason: "invalid_base_url", severity: .warning)
    }
    if raw == "invalidModel" {
      return .init(reason: "invalid_model", severity: .warning)
    }
    if raw == "invalidMessages" {
      return .init(reason: "invalid_messages", severity: .warning)
    }
    if raw.hasPrefix("conversationBusy(") {
      return .init(reason: "conversation_busy", severity: .warning)
    }
    if raw.hasPrefix("conversationNotFound(") {
      return .init(reason: "conversation_not_found", severity: .error)
    }
    if raw.hasPrefix("accountNotFound(") {
      return .init(reason: "account_not_found", severity: .error)
    }
    if raw.hasPrefix("providerNotFound(") {
      return .init(reason: "provider_not_found", severity: .error)
    }
    if raw == "uncertainCompletionConfirmationRequired" {
      return .init(reason: "uncertain_completion", severity: .warning)
    }
    if raw.hasPrefix("provider(status: ") {
      let afterPrefix = raw.dropFirst("provider(status: ".count)
      let digits = afterPrefix.prefix(while: { $0.isNumber })
      if let status = Int(digits) {
        return classify(httpStatus: status)
      }
      return .init(reason: "http_error", severity: .error)
    }
    if raw.hasPrefix("midStreamProvider(") {
      if let code = extractQuotedOptional(after: "code: Optional(\"", in: raw) {
        return classify(midStreamCode: code)
      }
      return .init(reason: "mid_stream_error", severity: .error)
    }
    if raw.hasPrefix("transport(") {
      if let reason = extractTransportReason(from: raw) {
        return classify(transportReason: reason)
      }
      if let status = extractKeychainStatus(from: raw) {
        return .init(reason: "keychain_status_\(abs(status))", severity: .error)
      }
      return .init(reason: "transport", severity: .error)
    }
    if raw.hasPrefix("invalidRequest(") {
      return classify(invalidRequestMessage: raw)
    }

    return .init(reason: "unknown", severity: .error)
  }

  public static func sanitizedProviderErrorCode(_ raw: String?) -> String? {
    guard let raw else { return nil }
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, trimmed.count <= 48 else { return nil }
    let allowed = trimmed.allSatisfy { character in
      character.isASCII && (character.isLetter || character.isNumber || "_-.".contains(character))
    }
    guard allowed else { return nil }
    return trimmed
  }

  public static func sanitizeSlug(_ raw: String, maximumLength: Int = maximumSlugLength) -> String {
    let limit = max(1, maximumLength)
    var result = ""
    result.reserveCapacity(min(raw.count, limit))
    var lastWasUnderscore = true

    for scalar in raw.lowercased().unicodeScalars {
      if (scalar >= "a" && scalar <= "z") || (scalar >= "0" && scalar <= "9") {
        if result.isEmpty, scalar >= "0", scalar <= "9" {
          result.append("e_")
          if result.count >= limit { break }
        }
        result.unicodeScalars.append(scalar)
        lastWasUnderscore = false
      } else if !lastWasUnderscore {
        result.append("_")
        lastWasUnderscore = true
      }
      if result.count >= limit {
        break
      }
    }

    while result.last == "_" {
      result.removeLast()
    }
    return result.isEmpty ? "unknown" : result
  }

  private static func composeSlug(_ prefix: String, _ suffix: String) -> String {
    let cleanSuffix = sanitizeSlug(suffix, maximumLength: maximumSlugLength)
    let cleanPrefix = sanitizeSlug(prefix, maximumLength: maximumSlugLength)
    guard cleanPrefix != "unknown" else { return cleanSuffix }
    guard cleanSuffix != "unknown" else {
      return sanitizeSlug("\(cleanPrefix)_unknown", maximumLength: maximumSlugLength)
    }
    if cleanPrefix.count + 1 + cleanSuffix.count <= maximumSlugLength {
      return "\(cleanPrefix)_\(cleanSuffix)"
    }
    // Preserve the diagnostic suffix when trimming to the 48-character token limit.
    let availablePrefixLength = maximumSlugLength - 1 - cleanSuffix.count
    guard availablePrefixLength >= 3 else {
      return cleanSuffix
    }
    let trimmedPrefix = sanitizeSlug(
      String(cleanPrefix.prefix(availablePrefixLength)),
      maximumLength: availablePrefixLength
    )
    return "\(trimmedPrefix)_\(cleanSuffix)"
  }

  // MARK: - Typed Error Classifiers

  private static func classify(providerError error: ProviderError) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .authenticationFailed:
      return .init(reason: "auth_401", severity: .warning)
    case .permissionDenied:
      return .init(reason: "permission_403", severity: .warning)
    case .insufficientCredits:
      return .init(reason: "insufficient_credits", severity: .warning)
    case .starterQuotaExhausted:
      return .init(reason: "starter_quota_exhausted", severity: .warning)
    case .starterUnavailable:
      return .init(reason: "starter_unavailable", severity: .warning)
    case .rateLimited:
      return .init(reason: "rate_limit_429", severity: .warning)
    case .modelUnavailable:
      return .init(reason: "model_unavailable", severity: .warning)
    case .invalidEndpoint:
      return .init(reason: "http_404", severity: .warning)
    case .provider(let status, _):
      return classify(httpStatus: status)
    case .midStreamProvider(let code, _):
      return classify(midStreamCode: code)
    case .transport(let message, _, let reason):
      if reason == .keychain || message.hasPrefix("Keychain ") {
        if let status = extractKeychainStatus(from: message) {
          return .init(reason: "keychain_status_\(abs(status))", severity: .error)
        }
        return .init(reason: "keychain_failed", severity: .error)
      }
      if let reason {
        return classify(transportReason: reason)
      }
      return .init(reason: "transport", severity: .error)
    case .invalidResponse:
      return .init(reason: "invalid_response", severity: .error)
    case .emptyOutput:
      return .init(reason: "empty_output", severity: .error)
    case .prematureStreamEnd:
      return .init(reason: "premature_stream_end", severity: .error)
    case .contextWindowExceeded:
      return .init(reason: "context_exceeded", severity: .warning)
    case .missingCredential:
      return .init(reason: "missing_credential", severity: .warning)
    case .invalidBaseURL:
      return .init(reason: "invalid_base_url", severity: .warning)
    case .invalidModel:
      return .init(reason: "invalid_model", severity: .warning)
    case .invalidMessages:
      return .init(reason: "invalid_messages", severity: .warning)
    case .invalidRequest(let message):
      return classify(invalidRequestMessage: message)
    case .unsafeHeader:
      return .init(reason: "unsafe_header", severity: .warning)
    case .invalidDefinition:
      return .init(reason: "invalid_definition", severity: .warning)
    case .duplicateProvider:
      return .init(reason: "duplicate_provider", severity: .warning)
    case .providerNotFound:
      return .init(reason: "provider_not_found", severity: .error)
    case .accountNotFound:
      return .init(reason: "account_not_found", severity: .error)
    case .duplicateAccount:
      return .init(reason: "duplicate_account", severity: .warning)
    case .unsupportedAPIFamily:
      return .init(reason: "unsupported_api_family", severity: .error)
    case .workspaceVersionUnsupported,
      .conversationVersionUnsupported,
      .libraryVersionUnsupported,
      .backupVersionUnsupported:
      return .init(reason: "schema_unsupported", severity: .warning)
    case .conversationNotFound:
      return .init(reason: "conversation_not_found", severity: .error)
    case .conversationBusy:
      return .init(reason: "conversation_busy", severity: .warning)
    case .chatMessageNotFound:
      return .init(reason: "message_not_found", severity: .error)
    case .uncertainCompletionConfirmationRequired:
      return .init(reason: "uncertain_completion", severity: .warning)
    case .importConflict:
      return .init(reason: "import_conflict", severity: .warning)
    case .credentialCleanupFailed:
      return .init(reason: "credential_cleanup_failed", severity: .error)
    }
  }

  private static func classify(httpStatus status: Int) -> BYOKAnalyticsErrorClassification {
    switch status {
    case 200:
      return .init(reason: "http_200_error", severity: .error)
    case 400:
      return .init(reason: "http_400", severity: .error)
    case 401:
      return .init(reason: "auth_401", severity: .warning)
    case 402:
      return .init(reason: "insufficient_credits", severity: .warning)
    case 403:
      return .init(reason: "permission_403", severity: .warning)
    case 404:
      return .init(reason: "http_404", severity: .warning)
    case 408:
      return .init(reason: "http_408", severity: .warning)
    case 413:
      return .init(reason: "http_413", severity: .warning)
    case 422:
      return .init(reason: "http_422", severity: .error)
    case 429:
      return .init(reason: "rate_limit_429", severity: .warning)
    case 500:
      return .init(reason: "http_500", severity: .error)
    case 502, 503, 504, 529:
      return .init(reason: "http_\(status)", severity: .warning)
    case 400..<500:
      return .init(reason: "http_4xx", severity: .error)
    case 500..<600:
      return .init(reason: "http_5xx", severity: .warning)
    default:
      return .init(reason: "http_error", severity: .error)
    }
  }

  private static func classify(midStreamCode rawCode: String?) -> BYOKAnalyticsErrorClassification {
    guard let code = sanitizedProviderErrorCode(rawCode)?.lowercased() else {
      return .init(reason: "mid_stream_error", severity: .error)
    }
    if code.contains("refusal") || code.contains("safety") || code.contains("content_filter")
      || code.contains("prohibited") || code.contains("recitation")
    {
      return .init(reason: "mid_stream_refusal", severity: .warning)
    }
    if code.contains("overload") || code.contains("resource_exhausted")
      || code.contains("unavailable") || code.contains("capacity")
    {
      return .init(reason: "mid_stream_overloaded", severity: .warning)
    }
    if code.contains("rate_limit") {
      return .init(reason: "rate_limit_429", severity: .warning)
    }
    if code.contains("context") || code.contains("max_tokens") || code.contains("too_long") {
      return .init(reason: "context_exceeded", severity: .warning)
    }
    if code.contains("quota") || code.contains("credit") || code.contains("billing") {
      return .init(reason: "insufficient_credits", severity: .warning)
    }
    if code.contains("invalid_request") || code.contains("bad_request") {
      return .init(reason: "mid_stream_invalid_request", severity: .error)
    }
    return .init(reason: "mid_stream_error", severity: .error)
  }

  private static func classify(
    transportReason reason: ProviderTransportFailureReason
  ) -> BYOKAnalyticsErrorClassification {
    switch reason {
    case .timedOut:
      return .init(reason: "transport_timeout", severity: .warning)
    case .offline:
      return .init(reason: "transport_offline", severity: .warning)
    case .dnsFailed:
      return .init(reason: "transport_dns", severity: .warning)
    case .cannotConnect:
      return .init(reason: "transport_cannot_connect", severity: .warning)
    case .connectionLost:
      return .init(reason: "transport_lost", severity: .warning)
    case .tlsFailed:
      return .init(reason: "transport_tls", severity: .warning)
    case .badURL:
      return .init(reason: "invalid_base_url", severity: .warning)
    case .redirectFailed:
      return .init(reason: "transport_redirect", severity: .error)
    case .cancelled:
      return .init(reason: "cancelled", severity: .warning)
    case .keychain:
      return .init(reason: "keychain_failed", severity: .error)
    case .other:
      return .init(reason: "transport_other", severity: .error)
    }
  }

  private static func classify(invalidRequestMessage message: String) -> BYOKAnalyticsErrorClassification {
    let lower = message.lowercased()
    if lower.contains("attachment") && (lower.contains("at most") || lower.contains("exceed")
      || lower.contains("larger than") || lower.contains("image limit") || lower.contains("empty"))
    {
      return .init(reason: "attachment_limit", severity: .warning)
    }
    if lower.contains("unsupported") && (lower.contains("image") || lower.contains("attachment")
      || lower.contains("file"))
    {
      return .init(reason: "attachment_unsupported", severity: .warning)
    }
    if lower.contains("saved attachment bytes are unavailable")
      || lower.contains("missing attachment")
    {
      return .init(reason: "attachment_blob_missing", severity: .error)
    }
    if lower.contains("output tokens") {
      return .init(reason: "max_output_tokens", severity: .warning)
    }
    if lower.contains("unsupported workspace") || lower.contains("unsupported mcp")
      || lower.contains("unsupported version")
    {
      return .init(reason: "schema_unsupported", severity: .warning)
    }
    if lower.contains("library entries") && (lower.contains("empty") || lower.contains("exceed")) {
      return .init(reason: "file_limit", severity: .warning)
    }
    if lower.contains("tool name") || lower.contains("duplicate tool") {
      return .init(reason: "tool_schema_invalid", severity: .error)
    }
    return .init(reason: "invalid_request", severity: .error)
  }

  private static func classify(mcpError error: MCPError) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .serverNotFound:
      return .init(reason: "server_not_found", severity: .error)
    case .invalidServer:
      return .init(reason: "invalid_server", severity: .warning)
    case .missingCredential:
      return .init(reason: "missing_credential", severity: .warning)
    case .authenticationFailed:
      return .init(reason: "auth_401", severity: .warning)
    case .permissionDenied:
      return .init(reason: "permission_403", severity: .warning)
    case .rateLimited:
      return .init(reason: "rate_limit_429", severity: .warning)
    case .invalidResponse:
      return .init(reason: "invalid_response", severity: .error)
    case .protocolError(let code, _):
      return .init(reason: "protocol_\(abs(code))", severity: .error)
    case .unsupportedProtocol:
      return .init(reason: "unsupported_protocol", severity: .warning)
    case .unsupportedLegacyTransport:
      return .init(reason: "legacy_transport", severity: .warning)
    case .toolNotFound:
      return .init(reason: "tool_not_found", severity: .error)
    case .invalidToolDefinition:
      return .init(reason: "invalid_tool_def", severity: .error)
    case .inputRequired:
      return .init(reason: "input_required", severity: .warning)
    case .transport(let message):
      if let status = extractKeychainStatus(from: message) {
        return .init(reason: "keychain_status_\(abs(status))", severity: .error)
      }
      if let httpStatus = extractMCPHTTPStatus(from: message) {
        return classify(httpStatus: httpStatus)
      }
      if message == "Legacy MCP probe required." {
        return .init(reason: "legacy_probe", severity: .warning)
      }
      return .init(reason: "transport", severity: .warning)
    }
  }

  private static func classify(
    migrationError error: BYOKStorageMigrationError
  ) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .newerVersion:
      return .init(reason: "schema_newer", severity: .warning)
    case .invalidJSON:
      return .init(reason: "migration_invalid_json", severity: .error)
    case .invalidRoot:
      return .init(reason: "migration_invalid_root", severity: .error)
    case .invalidSchemaVersion:
      return .init(reason: "migration_invalid_version", severity: .error)
    case .unavailableMigration:
      return .init(reason: "migration_unavailable", severity: .error)
    case .invalidMigrationOutput:
      return .init(reason: "migration_invalid_output", severity: .error)
    }
  }

  private static func classify(
    projectError error: ProjectWorkspaceError
  ) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .unsupportedVersion:
      return .init(reason: "schema_unsupported", severity: .warning)
    case .projectNotFound:
      return .init(reason: "not_found", severity: .error)
    case .loadFailurePreserved, .writesBlockedAfterLoadFailure:
      return .init(reason: "store_corrupt", severity: .error)
    case .invalidName, .nameTooLong, .duplicateName,
      .tooManyFiles, .emptyFile, .duplicateFileID,
      .fileTooLarge, .filesTooLarge,
      .invalidPresetName, .presetNameTooLong, .tooManyPresets, .duplicatePresetName:
      return .init(reason: "validation_limit", severity: .warning)
    }
  }

  private static func classify(catalogError error: ModelCatalogError) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .invalidURL:
      return .init(reason: "invalid_url", severity: .error)
    case .httpStatus(let code):
      return classify(httpStatus: code)
    case .payloadTooLarge:
      return .init(reason: "payload_too_large", severity: .error)
    case .invalidCatalog:
      return .init(reason: "invalid_catalog", severity: .error)
    }
  }

  private static func classify(
    searchIndexError error: ConversationSearchIndexError
  ) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .sqlite(_, let code, _):
      return .init(reason: "sqlite_\(abs(Int(code)))", severity: .error)
    case .unsupportedSchemaVersion:
      return .init(reason: "schema_unsupported", severity: .warning)
    case .invalidDatabaseState:
      return .init(reason: "sqlite_invalid_state", severity: .error)
    }
  }

  private static func classify(
    telemetryStoreError error: TelemetryStoreError
  ) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .sqlite(_, let code, _):
      return .init(reason: "sqlite_\(abs(Int(code)))", severity: .error)
    case .unsupportedSchemaVersion:
      return .init(reason: "schema_unsupported", severity: .warning)
    case .invalidDatabaseState:
      return .init(reason: "sqlite_invalid_state", severity: .error)
    }
  }

  private static func classify(decodingError error: DecodingError) -> BYOKAnalyticsErrorClassification {
    switch error {
    case .keyNotFound:
      return .init(reason: "decode_key_missing", severity: .error)
    case .typeMismatch:
      return .init(reason: "decode_type_mismatch", severity: .error)
    case .valueNotFound:
      return .init(reason: "decode_value_missing", severity: .error)
    case .dataCorrupted:
      return .init(reason: "decode_corrupted", severity: .error)
    @unknown default:
      return .init(reason: "decode_failed", severity: .error)
    }
  }

  private static func classify(cocoaError error: CocoaError) -> BYOKAnalyticsErrorClassification {
    switch error.code {
    case .fileNoSuchFile, .fileReadNoSuchFile:
      return .init(reason: "file_missing", severity: .error)
    case .fileReadNoPermission, .fileWriteNoPermission:
      return .init(reason: "file_permission", severity: .warning)
    case .fileWriteOutOfSpace:
      return .init(reason: "disk_full", severity: .warning)
    case .fileWriteVolumeReadOnly:
      return .init(reason: "volume_readonly", severity: .warning)
    case .fileReadCorruptFile:
      return .init(reason: "file_corrupt", severity: .error)
    case .userCancelled:
      return .init(reason: "cancelled", severity: .warning)
    default:
      return .init(reason: "cocoa_\(abs(error.code.rawValue))", severity: .error)
    }
  }

  private static func classify(posixError error: POSIXError) -> BYOKAnalyticsErrorClassification {
    switch error.code {
    case .ENOSPC:
      return .init(reason: "disk_full", severity: .warning)
    case .EACCES, .EPERM:
      return .init(reason: "file_permission", severity: .warning)
    case .ENOENT:
      return .init(reason: "file_missing", severity: .error)
    default:
      return .init(reason: "posix_\(abs(Int(error.code.rawValue)))", severity: .error)
    }
  }

  private static func classify(nsError: NSError) -> BYOKAnalyticsErrorClassification {
    if nsError.domain == NSURLErrorDomain {
      return classify(
        transportReason: ProviderTransportFailureReason(
          urlErrorCode: URLError.Code(rawValue: nsError.code)
        )
      )
    }
    if nsError.domain == NSCocoaErrorDomain {
      return classify(cocoaError: CocoaError(CocoaError.Code(rawValue: nsError.code)))
    }
    if nsError.domain == NSPOSIXErrorDomain,
      let code = POSIXError.Code(rawValue: Int32(nsError.code))
    {
      return classify(posixError: POSIXError(code))
    }
    #if canImport(Darwin)
      if nsError.domain == NSOSStatusErrorDomain {
        return .init(reason: "osstatus_\(abs(nsError.code))", severity: .error)
      }
    #endif
    let lastSegment = nsError.domain
      .split(separator: ".")
      .last
      .map(String.init) ?? nsError.domain
    let domainSlug = sanitizeSlug(lastSegment, maximumLength: 20)
    if domainSlug == "unknown" {
      return .init(reason: "err_\(abs(nsError.code))", severity: .error)
    }
    return .init(reason: "\(domainSlug)_\(abs(nsError.code))", severity: .error)
  }

  // MARK: - Structured Parsing Helpers

  private static func extractKeychainStatus(from message: String) -> Int? {
    guard let range = message.range(of: "status ") else { return nil }
    let tail = message[range.upperBound...]
    let token = tail.prefix(while: { $0 == "-" || $0.isNumber })
    return Int(token)
  }

  private static func extractMCPHTTPStatus(from message: String) -> Int? {
    guard let range = message.range(of: "HTTP ") else { return nil }
    let tail = message[range.upperBound...]
    let token = tail.prefix(while: { $0.isNumber })
    return Int(token)
  }

  private static func extractQuotedOptional(after marker: String, in text: String) -> String? {
    guard let start = text.range(of: marker)?.upperBound else { return nil }
    let remainder = text[start...]
    guard let end = remainder.firstIndex(of: "\"") else { return nil }
    return String(remainder[..<end])
  }

  private static func extractTransportReason(from text: String) -> ProviderTransportFailureReason? {
    for reason in ProviderTransportFailureReason.allCases {
      let caseName: String
      switch reason {
      case .timedOut: caseName = ".timedOut)"
      case .offline: caseName = ".offline)"
      case .dnsFailed: caseName = ".dnsFailed)"
      case .cannotConnect: caseName = ".cannotConnect)"
      case .connectionLost: caseName = ".connectionLost)"
      case .tlsFailed: caseName = ".tlsFailed)"
      case .badURL: caseName = ".badURL)"
      case .redirectFailed: caseName = ".redirectFailed)"
      case .cancelled: caseName = ".cancelled)"
      case .keychain: caseName = ".keychain)"
      case .other: caseName = ".other)"
      }
      if text.contains(caseName) {
        return reason
      }
    }
    return nil
  }
}
