import Foundation

#if canImport(FoundationNetworking)
  import FoundationNetworking
#endif

/// Handles `GET /v1/status` and OpenAI-compatible SSE `POST /v1/chat/completions`
/// against the Starter Preview proxy (`ai-proxy-server`).
public actor StarterPreviewService: ProviderStreamingRuntime {
  public let configuration: StarterPreviewConfiguration
  private let installationIDStore: any StarterInstallationIDStore
  private let transport: any ProviderHTTPTransport
  private var availability: StarterPreviewAvailability = .unknown
  private var observers: [UUID: AsyncStream<StarterPreviewAvailability>.Continuation] = [:]

  public init(
    configuration: StarterPreviewConfiguration,
    installationIDStore: any StarterInstallationIDStore,
    transport: any ProviderHTTPTransport = URLSessionProviderHTTPTransport()
  ) {
    self.configuration = configuration
    self.installationIDStore = installationIDStore
    self.transport = transport
  }

  public func currentAvailability() -> StarterPreviewAvailability {
    availability
  }

  public func availabilityUpdates() -> AsyncStream<StarterPreviewAvailability> {
    let id = UUID()
    let pair = AsyncStream<StarterPreviewAvailability>.makeStream()
    pair.continuation.yield(availability)
    observers[id] = pair.continuation
    pair.continuation.onTermination = { @Sendable _ in
      Task { await self.removeObserver(id) }
    }
    return pair.stream
  }

  private func removeObserver(_ id: UUID) {
    observers.removeValue(forKey: id)
  }

  private func updateAvailability(_ next: StarterPreviewAvailability) {
    guard availability != next else { return }
    availability = next
    for continuation in observers.values {
      continuation.yield(next)
    }
  }

  @discardableResult
  public func refreshStatus() async -> StarterPreviewAvailability {
    do {
      let installationID = try await installationIDStore.loadOrCreateInstallationID()
      let url = try ProviderHTTP.endpoint(
        baseURL: configuration.baseURL,
        path: configuration.statusPath,
        allowsLocalHTTP: false
      )
      var request = URLRequest(url: url)
      request.httpMethod = "GET"
      request.timeoutInterval = 20
      applyAuthHeaders(to: &request, installationID: installationID, requestID: nil, acceptsEventStream: false)

      let response = try await transport.data(for: request)
      if (200..<300).contains(response.statusCode) {
        let decoded = try JSONDecoder().decode(StatusResponseWire.self, from: response.data)
        if !decoded.enabled {
          let next = StarterPreviewAvailability.unavailable(
            message: "Starter Preview is temporarily unavailable. Add your own API key to chat."
          )
          updateAvailability(next)
          return next
        }
        let quota = decoded.usage.toQuota()
        let next: StarterPreviewAvailability = quota.isExhausted
          ? .exhausted(quota)
          : .available(quota)
        updateAvailability(next)
        return next
      }

      let mapped = mapErrorResponse(status: response.statusCode, data: response.data, headers: response.headers)
      applyAvailabilitySideEffect(for: mapped.code, message: mapped.message)
      return availability
    } catch {
      // Keep `.unknown` or prior known state on transient transport failures so
      // offline/flaky startup does not permanently hide Starter Preview.
      return availability
    }
  }

  public func stream(
    request: ProviderRequest,
    accountID: ProviderAccountID
  ) async throws -> AsyncThrowingStream<ProviderStreamEvent, Error> {
    guard StarterPreviewTarget.isStarterAccount(accountID) else {
      throw ProviderError.accountNotFound(accountID)
    }

    if case .exhausted = availability {
      throw ProviderError.starterQuotaExhausted
    }

    let installationID = try await installationIDStore.loadOrCreateInstallationID()
    let url = try ProviderHTTP.endpoint(
      baseURL: configuration.baseURL,
      path: configuration.chatCompletionsPath,
      allowsLocalHTTP: false
    )
    let wireMessages = Self.prepareWireMessages(
      from: request.messages,
      maxMessages: configuration.maxMessages,
      maxInputChars: configuration.maxInputChars
    )
    guard !wireMessages.isEmpty else {
      throw ProviderError.invalidMessages
    }

    let maxTokens = min(
      request.options.maxOutputTokens ?? configuration.maxOutputTokens,
      configuration.maxOutputTokens
    )
    let payload = ChatCompletionsRequestWire(
      model: StarterPreviewTarget.modelID.rawValue,
      messages: wireMessages,
      stream: true,
      streamOptions: .init(includeUsage: true),
      maxTokens: maxTokens,
      temperature: request.options.temperature
    )
    let bodyData = try JSONEncoder().encode(payload)

    var urlRequest = URLRequest(url: url)
    urlRequest.httpMethod = "POST"
    urlRequest.httpBody = bodyData
    urlRequest.timeoutInterval = 60
    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
    applyAuthHeaders(
      to: &urlRequest,
      installationID: installationID,
      requestID: UUID().uuidString.lowercased(),
      acceptsEventStream: true
    )

    let httpStream = try await transport.stream(for: urlRequest)

    guard (200..<300).contains(httpStream.statusCode) else {
      var errorBody = Data()
      for try await chunk in httpStream.chunks {
        errorBody.append(chunk)
        if errorBody.count >= 65_536 { break }
      }
      let mapped = mapErrorResponse(
        status: httpStream.statusCode,
        data: errorBody,
        headers: httpStream.headers
      )
      applyAvailabilitySideEffect(for: mapped.code, message: mapped.message)
      throw mapped.error
    }

    let headerQuota = Self.parseQuotaHeaders(
      httpStream.headers,
      fallbackLimit: availability.limitMessages
    )
    let contentType = Self.headerValue("content-type", in: httpStream.headers)?.lowercased() ?? ""

    return AsyncThrowingStream { continuation in
      let task = Task {
        do {
          if contentType.contains("application/json") && !contentType.contains("text/event-stream") {
            var jsonData = Data()
            for try await chunk in httpStream.chunks {
              try Task.checkCancellation()
              jsonData.append(chunk)
            }
            let response = try Self.decodeNonStreamingResponse(
              from: jsonData,
              accountID: accountID
            )
            if !response.text.isEmpty {
              continuation.yield(.textDelta(response.text))
            }
            if let usage = response.usage {
              continuation.yield(.usage(usage))
            }
            continuation.yield(.completed(response))
            await self.recordTurnSucceeded(headerQuota: headerQuota)
            continuation.finish()
            return
          }

          var decoder = SSEDecoder()
          var accumulatedText = ""
          var accumulatedReasoning = ""
          var responseID: String?
          var responseModelID: ModelID = StarterPreviewTarget.modelID
          var finishReason: String?
          var latestUsage: ProviderUsage?
          var sawDone = false

          func process(_ events: [ServerSentEvent]) throws {
            for event in events {
              let data = event.data.trimmingCharacters(in: .whitespacesAndNewlines)
              guard !data.isEmpty else { continue }
              if data == "[DONE]" {
                sawDone = true
                return
              }
              guard let payloadData = data.data(using: .utf8) else { continue }
              let chunk: ChatCompletionChunkWire
              do {
                chunk = try JSONDecoder().decode(ChatCompletionChunkWire.self, from: payloadData)
              } catch {
                continue
              }

              if let midStreamError = chunk.error {
                throw Self.mapMidStreamError(midStreamError)
              }

              if let id = chunk.id, !id.isEmpty {
                responseID = id
              }
              if let model = chunk.model, !model.isEmpty {
                responseModelID = ModelID(rawValue: model)
              }
              if let usage = chunk.usage?.toProviderUsage() {
                latestUsage = usage
                continuation.yield(.usage(usage))
              }
              for choice in chunk.choices ?? [] {
                if let delta = choice.delta {
                  if let reasoning = delta.reasoningContent ?? delta.reasoning, !reasoning.isEmpty {
                    accumulatedReasoning += reasoning
                    continuation.yield(.reasoningDelta(reasoning))
                  }
                  if let content = delta.content, !content.isEmpty {
                    accumulatedText += content
                    continuation.yield(.textDelta(content))
                  }
                }
                if let reason = choice.finishReason, !reason.isEmpty {
                  finishReason = reason
                }
              }
            }
          }

          for try await chunk in httpStream.chunks {
            try Task.checkCancellation()
            let events = try decoder.append(chunk)
            try process(events)
            if sawDone { break }
          }
          if !sawDone {
            let tailEvents = try decoder.finish()
            try process(tailEvents)
          }

          guard !accumulatedText.isEmpty || !accumulatedReasoning.isEmpty else {
            throw ProviderError.emptyOutput
          }

          let completed = ProviderResponse(
            id: responseID,
            text: accumulatedText,
            reasoning: accumulatedReasoning,
            providerID: StarterPreviewTarget.providerID,
            accountID: accountID,
            modelID: responseModelID,
            finishReason: finishReason,
            usage: latestUsage
          )
          continuation.yield(.completed(completed))
          await self.recordTurnSucceeded(headerQuota: headerQuota)
          continuation.finish()
        } catch is CancellationError {
          continuation.finish(throwing: CancellationError())
        } catch let error as ProviderError {
          if case .starterQuotaExhausted = error {
            await self.markExhausted()
          } else if case .starterUnavailable(let message) = error {
            await self.markUnavailable(message)
          }
          continuation.finish(throwing: error)
        } catch {
          continuation.finish(
            throwing: ProviderError.transport(
              message: error.localizedDescription,
              completionUnknown: true,
              reason: ProviderTransportFailureReason(error: error)
            )
          )
        }
      }
      continuation.onTermination = { @Sendable _ in
        task.cancel()
      }
    }
  }

  // MARK: - Quota State Transitions

  private func recordTurnSucceeded(headerQuota: StarterPreviewQuota?) {
    if let headerQuota {
      updateAvailability(headerQuota.isExhausted ? .exhausted(headerQuota) : .available(headerQuota))
      return
    }
    switch availability {
    case .available(let quota):
      let nextRemaining = max(0, quota.totalRemaining - 1)
      let nextQuota = StarterPreviewQuota(
        limit: quota.limit,
        used: min(quota.limit, quota.used + 1),
        remaining: max(0, quota.remaining - 1),
        totalRemaining: nextRemaining,
        period: quota.period
      )
      updateAvailability(nextQuota.isExhausted ? .exhausted(nextQuota) : .available(nextQuota))
    case .unknown:
      let limit = StarterPreviewTarget.defaultLimit
      let nextQuota = StarterPreviewQuota(
        limit: limit,
        used: 1,
        remaining: max(0, limit - 1),
        totalRemaining: max(0, limit - 1),
        period: "lifetime"
      )
      updateAvailability(nextQuota.isExhausted ? .exhausted(nextQuota) : .available(nextQuota))
      Task { _ = await self.refreshStatus() }
    case .exhausted, .disabled, .unavailable:
      break
    }
  }

  private func markExhausted() {
    let limit = availability.limitMessages
    let exhausted = StarterPreviewQuota(
      limit: limit,
      used: limit,
      remaining: 0,
      totalRemaining: 0,
      period: "lifetime"
    )
    updateAvailability(.exhausted(exhausted))
  }

  private func markUnavailable(_ message: String) {
    updateAvailability(.unavailable(message: message))
  }

  // MARK: - Request & Error Helpers

  private func applyAuthHeaders(
    to request: inout URLRequest,
    installationID: String,
    requestID: String?,
    acceptsEventStream: Bool
  ) {
    request.setValue(configuration.appID, forHTTPHeaderField: "X-App-ID")
    request.setValue(configuration.appKey, forHTTPHeaderField: "X-App-Key")
    request.setValue(installationID, forHTTPHeaderField: "X-Installation-ID")
    if let requestID {
      request.setValue(requestID, forHTTPHeaderField: "X-Request-ID")
    }
    if let appVersion = configuration.appVersion, !appVersion.isEmpty {
      request.setValue(appVersion, forHTTPHeaderField: "X-App-Version")
    }
    if let appBuild = configuration.appBuild, !appBuild.isEmpty {
      request.setValue(appBuild, forHTTPHeaderField: "X-App-Build")
    }
    request.setValue(
      acceptsEventStream ? "text/event-stream" : "application/json",
      forHTTPHeaderField: "Accept"
    )
  }

  private func applyAvailabilitySideEffect(for code: String?, message: String) {
    switch code {
    case "lifetime_quota_exceeded", "monthly_quota_exceeded":
      markExhausted()
    case "app_budget_reached", "global_budget_reached", "service_disabled",
      "app_disabled", "capability_disabled", "model_unavailable",
      "installation_disabled", "unauthorized":
      markUnavailable(message)
    default:
      break
    }
  }

  private struct MappedProxyError {
    let code: String?
    let message: String
    let error: ProviderError
  }

  private func mapErrorResponse(
    status: Int,
    data: Data,
    headers: [String: String]
  ) -> MappedProxyError {
    let decoded = try? JSONDecoder().decode(ProxyErrorEnvelopeWire.self, from: data)
    let code = decoded?.error?.code
    let retryAfter = decoded?.error?.retryAfter ?? Self.headerValue("retry-after", in: headers)
    let fallbackMessage = decoded?.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines)
    let message = (fallbackMessage?.isEmpty == false ? fallbackMessage! : nil)
      ?? "Starter Preview returned HTTP \(status)."

    switch code {
    case "lifetime_quota_exceeded", "monthly_quota_exceeded":
      return .init(
        code: code,
        message: message,
        error: .starterQuotaExhausted
      )
    case "app_budget_reached", "global_budget_reached", "service_disabled",
      "app_disabled", "capability_disabled", "model_unavailable",
      "installation_disabled", "unauthorized":
      return .init(
        code: code,
        message: "Starter Preview is temporarily unavailable. Connect your own API key to continue chatting.",
        error: .starterUnavailable(
          "Starter Preview is temporarily unavailable. Connect your own API key to continue chatting."
        )
      )
    case "rate_limited", "provider_rate_limited":
      return .init(
        code: code,
        message: message,
        error: .rateLimited(retryAfter: retryAfter)
      )
    case "invalid_request", "invalid_input":
      return .init(code: code, message: message, error: .invalidRequest(message))
    default:
      if status == 429 {
        return .init(code: code, message: message, error: .rateLimited(retryAfter: retryAfter))
      }
      if status == 401 || status == 403 {
        return .init(
          code: code,
          message: "Starter Preview is unavailable in this build. Connect your own API key to chat.",
          error: .starterUnavailable(
            "Starter Preview is unavailable in this build. Connect your own API key to chat."
          )
        )
      }
      return .init(code: code, message: message, error: .provider(status: status, message: message))
    }
  }

  private static func mapMidStreamError(_ error: ProxyErrorBodyWire) -> ProviderError {
    let message = error.message?.trimmingCharacters(in: .whitespacesAndNewlines)
    switch error.code {
    case "lifetime_quota_exceeded", "monthly_quota_exceeded":
      return .starterQuotaExhausted
    case "app_budget_reached", "global_budget_reached", "service_disabled",
      "app_disabled", "capability_disabled", "model_unavailable":
      return .starterUnavailable(
        "Starter Preview is temporarily unavailable. Connect your own API key to continue chatting."
      )
    case "rate_limited", "provider_rate_limited":
      return .rateLimited(retryAfter: error.retryAfter)
    default:
      return .midStreamProvider(
        code: error.code,
        message: (message?.isEmpty == false ? message! : "Starter Preview stream failed.")
      )
    }
  }

  static func prepareWireMessages(
    from messages: [ProviderMessage],
    maxMessages: Int,
    maxInputChars: Int
  ) -> [ChatMessageWire] {
    var systemMessages: [ChatMessageWire] = []
    var conversational: [ChatMessageWire] = []

    for message in messages {
      let trimmed = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty else { continue }
      switch message.role {
      case .system:
        systemMessages.append(.init(role: "system", content: trimmed))
      case .user:
        conversational.append(.init(role: "user", content: trimmed))
      case .assistant:
        conversational.append(.init(role: "assistant", content: trimmed))
      case .tool:
        continue
      }
    }

    guard !conversational.isEmpty else { return [] }

    let keptSystem = systemMessages.first.map {
      ChatMessageWire(role: "system", content: String($0.content.prefix(min(2_000, maxInputChars / 4))))
    }
    let systemBudget = keptSystem?.content.count ?? 0
    let remainingCharBudget = max(512, maxInputChars - systemBudget)

    var selectedReversed: [ChatMessageWire] = []
    var usedChars = 0
    let maxConversational = max(1, maxMessages - (keptSystem == nil ? 0 : 1))

    for message in conversational.reversed() {
      guard selectedReversed.count < maxConversational else { break }
      let count = message.content.count
      if selectedReversed.isEmpty && count > remainingCharBudget {
        selectedReversed.append(
          .init(role: message.role, content: String(message.content.prefix(remainingCharBudget)))
        )
        break
      }
      if usedChars + count > remainingCharBudget {
        break
      }
      selectedReversed.append(message)
      usedChars += count
    }

    var result: [ChatMessageWire] = []
    if let keptSystem {
      result.append(keptSystem)
    }
    result.append(contentsOf: selectedReversed.reversed())
    return result
  }

  private static func parseQuotaHeaders(
    _ headers: [String: String],
    fallbackLimit: Int
  ) -> StarterPreviewQuota? {
    let rawRemaining =
      headerValue("x-ai-proxy-usage-remaining", in: headers)
      ?? headerValue("x-quota-remaining", in: headers)
      ?? headerValue("x-starter-remaining", in: headers)
    guard let rawRemaining, let remaining = Int(rawRemaining.trimmingCharacters(in: .whitespaces)) else {
      return nil
    }
    let rawLimit =
      headerValue("x-ai-proxy-usage-limit", in: headers)
      ?? headerValue("x-quota-limit", in: headers)
      ?? headerValue("x-starter-limit", in: headers)
    let limit = rawLimit.flatMap { Int($0.trimmingCharacters(in: .whitespaces)) } ?? fallbackLimit
    let rawUsed = headerValue("x-ai-proxy-usage-used", in: headers)
    let used = rawUsed.flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }
      ?? max(0, limit - remaining)
    let period = headerValue("x-ai-proxy-usage-period", in: headers)?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return StarterPreviewQuota(
      limit: limit,
      used: used,
      remaining: remaining,
      totalRemaining: remaining,
      period: (period?.isEmpty == false ? period : "lifetime")
    )
  }

  private static func headerValue(_ name: String, in headers: [String: String]) -> String? {
    let target = name.lowercased()
    for (key, value) in headers where key.lowercased() == target {
      return value
    }
    return nil
  }

  private static func decodeNonStreamingResponse(
    from data: Data,
    accountID: ProviderAccountID
  ) throws -> ProviderResponse {
    let decoded: ChatCompletionResponseWire
    do {
      decoded = try JSONDecoder().decode(ChatCompletionResponseWire.self, from: data)
    } catch {
      throw ProviderError.invalidResponse
    }
    guard let first = decoded.choices?.first else {
      throw ProviderError.emptyOutput
    }
    let text = first.message?.content ?? ""
    let reasoning = first.message?.reasoningContent ?? first.message?.reasoning ?? ""
    guard !text.isEmpty || !reasoning.isEmpty else {
      throw ProviderError.emptyOutput
    }
    return ProviderResponse(
      id: decoded.id,
      text: text,
      reasoning: reasoning,
      providerID: StarterPreviewTarget.providerID,
      accountID: accountID,
      modelID: decoded.model.map(ModelID.init(rawValue:)) ?? StarterPreviewTarget.modelID,
      finishReason: first.finishReason,
      usage: decoded.usage?.toProviderUsage()
    )
  }
}

/// Composite streaming runtime that routes the reserved Starter Preview target
/// to `StarterPreviewService` and all user-configured accounts to `ProviderRuntime`.
public struct RoutingProviderStreamingRuntime: ProviderStreamingRuntime, Sendable {
  private let primary: any ProviderStreamingRuntime
  private let starterPreview: StarterPreviewService?

  public init(
    primary: any ProviderStreamingRuntime,
    starterPreview: StarterPreviewService?
  ) {
    self.primary = primary
    self.starterPreview = starterPreview
  }

  public func stream(
    request: ProviderRequest,
    accountID: ProviderAccountID
  ) async throws -> AsyncThrowingStream<ProviderStreamEvent, Error> {
    if StarterPreviewTarget.isStarterAccount(accountID) {
      guard let starterPreview else {
        throw ProviderError.starterUnavailable(
          "Starter Preview is not configured in this build. Add your own API key to chat."
        )
      }
      return try await starterPreview.stream(request: request, accountID: accountID)
    }
    return try await primary.stream(request: request, accountID: accountID)
  }
}

// MARK: - Wire Models

private struct StatusResponseWire: Decodable {
  struct UsageWire: Decodable {
    let limit: Int
    let used: Int
    let remaining: Int
    let totalRemaining: Int?
    let period: String?

    func toQuota() -> StarterPreviewQuota {
      StarterPreviewQuota(
        limit: limit,
        used: used,
        remaining: remaining,
        totalRemaining: totalRemaining ?? remaining,
        period: period
      )
    }
  }

  let enabled: Bool
  let usage: UsageWire
}

struct ChatMessageWire: Encodable, Equatable {
  let role: String
  let content: String
}

private struct ChatCompletionsRequestWire: Encodable {
  struct StreamOptionsWire: Encodable {
    let includeUsage: Bool
    enum CodingKeys: String, CodingKey {
      case includeUsage = "include_usage"
    }
  }

  let model: String
  let messages: [ChatMessageWire]
  let stream: Bool
  let streamOptions: StreamOptionsWire
  let maxTokens: Int
  let temperature: Double?

  enum CodingKeys: String, CodingKey {
    case model
    case messages
    case stream
    case streamOptions = "stream_options"
    case maxTokens = "max_tokens"
    case temperature
  }
}

private struct ProxyErrorBodyWire: Decodable {
  let code: String?
  let message: String?
  let retryAfter: String?
}

private struct ProxyErrorEnvelopeWire: Decodable {
  let error: ProxyErrorBodyWire?
}

private struct StarterUsageWire: Decodable {
  struct PromptTokensDetailsWire: Decodable {
    let cachedTokens: Int?
    enum CodingKeys: String, CodingKey {
      case cachedTokens = "cached_tokens"
    }
  }

  struct CompletionTokensDetailsWire: Decodable {
    let reasoningTokens: Int?
    enum CodingKeys: String, CodingKey {
      case reasoningTokens = "reasoning_tokens"
    }
  }

  let promptTokens: Int?
  let completionTokens: Int?
  let promptCacheHitTokens: Int?
  let promptTokensDetails: PromptTokensDetailsWire?
  let completionTokensDetails: CompletionTokensDetailsWire?

  enum CodingKeys: String, CodingKey {
    case promptTokens = "prompt_tokens"
    case completionTokens = "completion_tokens"
    case promptCacheHitTokens = "prompt_cache_hit_tokens"
    case promptTokensDetails = "prompt_tokens_details"
    case completionTokensDetails = "completion_tokens_details"
  }

  func toProviderUsage() -> ProviderUsage {
    ProviderUsage(
      inputTokens: promptTokens,
      outputTokens: completionTokens,
      cachedInputTokens: promptCacheHitTokens ?? promptTokensDetails?.cachedTokens,
      reasoningTokens: completionTokensDetails?.reasoningTokens
    )
  }
}

private struct ChatCompletionChunkWire: Decodable {
  struct ChoiceWire: Decodable {
    struct DeltaWire: Decodable {
      let content: String?
      let reasoningContent: String?
      let reasoning: String?

      enum CodingKeys: String, CodingKey {
        case content
        case reasoningContent = "reasoning_content"
        case reasoning
      }
    }

    let delta: DeltaWire?
    let finishReason: String?

    enum CodingKeys: String, CodingKey {
      case delta
      case finishReason = "finish_reason"
    }
  }

  let id: String?
  let model: String?
  let choices: [ChoiceWire]?
  let usage: StarterUsageWire?
  let error: ProxyErrorBodyWire?
}

private struct ChatCompletionResponseWire: Decodable {
  struct ChoiceWire: Decodable {
    struct MessageWire: Decodable {
      let content: String?
      let reasoningContent: String?
      let reasoning: String?

      enum CodingKeys: String, CodingKey {
        case content
        case reasoningContent = "reasoning_content"
        case reasoning
      }
    }

    let message: MessageWire?
    let finishReason: String?

    enum CodingKeys: String, CodingKey {
      case message
      case finishReason = "finish_reason"
    }
  }

  let id: String?
  let model: String?
  let choices: [ChoiceWire]?
  let usage: StarterUsageWire?
}
