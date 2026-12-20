import Foundation

public struct ProviderID: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral,
  CustomStringConvertible
{
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }
  public var description: String { rawValue }
}

public struct ProviderAccountID: RawRepresentable, Hashable, Codable, Sendable,
  ExpressibleByStringLiteral, CustomStringConvertible
{
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }
  public var description: String { rawValue }
}

public struct ModelID: RawRepresentable, Hashable, Codable, Sendable, ExpressibleByStringLiteral,
  CustomStringConvertible
{
  public let rawValue: String
  public init(rawValue: String) { self.rawValue = rawValue }
  public init(stringLiteral value: String) { self.rawValue = value }
  public var description: String { rawValue }
}

public enum ProviderMessageRole: String, Codable, Sendable { case system, user, assistant, tool }

public struct ProviderMessage: Codable, Sendable, Equatable {
  public var role: ProviderMessageRole
  public var content: String
  public var reasoning: String?
  public var attachments: [ChatAttachment]?
  public var toolCalls: [ChatToolCall]?
  public var toolResults: [ChatToolResult]?
  public var toolContinuation: ProviderToolContinuation?

  public init(
    role: ProviderMessageRole,
    content: String,
    reasoning: String? = nil,
    attachments: [ChatAttachment]? = nil,
    toolCalls: [ChatToolCall]? = nil,
    toolResults: [ChatToolResult]? = nil,
    toolContinuation: ProviderToolContinuation? = nil
  ) {
    self.role = role
    self.content = content
    self.reasoning = reasoning
    self.attachments = attachments
    self.toolCalls = toolCalls
    self.toolResults = toolResults
    self.toolContinuation = toolContinuation
  }
}

public enum ReasoningEffort: String, Codable, Hashable, Sendable, CaseIterable {
  case minimal, low, medium, high, xhigh, max

  public var title: String {
    switch self {
    case .minimal: "Minimal"
    case .low: "Low"
    case .medium: "Medium"
    case .high: "High"
    case .xhigh: "Extra High"
    case .max: "Max"
    }
  }
}

public struct ReasoningOptions: Codable, Sendable, Equatable {
  public var enabled: Bool?
  public var effort: ReasoningEffort?
  public var maxTokens: Int?
  public var excludeFromResponse: Bool
  public init(
    enabled: Bool? = nil, effort: ReasoningEffort? = nil, maxTokens: Int? = nil,
    excludeFromResponse: Bool = false
  ) {
    self.enabled = enabled
    self.effort = effort
    self.maxTokens = maxTokens
    self.excludeFromResponse = excludeFromResponse
  }
}

public enum OpenRouterSort: String, Codable, Sendable, CaseIterable {
  case price, throughput, latency
}
public enum OpenRouterDataCollection: String, Codable, Sendable, CaseIterable { case allow, deny }

public struct OpenRouterRoutingOptions: Codable, Sendable, Equatable {
  public var providerOrder: [String]
  public var allowFallbacks: Bool?
  public var requireParameters: Bool?
  public var dataCollection: OpenRouterDataCollection?
  public var zeroDataRetention: Bool?
  public var sort: OpenRouterSort?
  public init(
    providerOrder: [String] = [],
    allowFallbacks: Bool? = nil,
    requireParameters: Bool? = nil,
    dataCollection: OpenRouterDataCollection? = nil,
    zeroDataRetention: Bool? = nil,
    sort: OpenRouterSort? = nil
  ) {
    self.providerOrder = providerOrder
    self.allowFallbacks = allowFallbacks
    self.requireParameters = requireParameters
    self.dataCollection = dataCollection
    self.zeroDataRetention = zeroDataRetention
    self.sort = sort
  }
}

public struct WebSearchOptions: Codable, Sendable, Equatable, Hashable {
  public var enabled: Bool
  public var maxUses: Int?

  public init(enabled: Bool = false, maxUses: Int? = nil) {
    self.enabled = enabled
    self.maxUses = maxUses
  }
}

public struct ProviderRequestOptions: Codable, Sendable, Equatable {
  public var temperature: Double?
  public var topP: Double?
  public var maxOutputTokens: Int?
  public var reasoning: ReasoningOptions?
  public var openRouterRouting: OpenRouterRoutingOptions?
  public var webSearch: WebSearchOptions?
  /// Optional per-conversation overrides keyed by `BuiltInToolID.rawValue`.
  /// Omitted keys inherit `BuiltInToolDescriptor.defaultEnabled`.
  public var builtInTools: [String: Bool]?
  public init(
    temperature: Double? = nil,
    topP: Double? = nil,
    maxOutputTokens: Int? = nil,
    reasoning: ReasoningOptions? = nil,
    openRouterRouting: OpenRouterRoutingOptions? = nil,
    webSearch: WebSearchOptions? = nil,
    builtInTools: [String: Bool]? = nil
  ) {
    self.temperature = temperature
    self.topP = topP
    self.maxOutputTokens = maxOutputTokens
    self.reasoning = reasoning
    self.openRouterRouting = openRouterRouting
    self.webSearch = webSearch
    self.builtInTools = builtInTools
  }

  public func isBuiltInToolEnabled(_ id: BuiltInToolID) -> Bool {
    builtInTools?[id.rawValue] ?? BuiltInToolDescriptor.descriptor(for: id).defaultEnabled
  }

  public mutating func setBuiltInTool(_ id: BuiltInToolID, enabled: Bool) {
    let defaultValue = BuiltInToolDescriptor.descriptor(for: id).defaultEnabled
    if enabled == defaultValue {
      builtInTools?.removeValue(forKey: id.rawValue)
      if builtInTools?.isEmpty == true {
        builtInTools = nil
      }
    } else {
      var updated = builtInTools ?? [:]
      updated[id.rawValue] = enabled
      builtInTools = updated
    }
  }
}

public struct ProviderRequest: Sendable, Equatable {
  public var model: ModelID
  public var messages: [ProviderMessage]
  public var options: ProviderRequestOptions
  public var tools: [ChatToolDefinition]
  /// A turn-scoped snapshot shared by context preparation and serialization.
  public var capabilities: ResolvedModelCapabilities?
  /// Optional stable, opaque cache affinity key (for example derived from conversation ID).
  public var promptCacheKey: String?
  public init(
    model: ModelID,
    messages: [ProviderMessage],
    options: ProviderRequestOptions = .init(),
    tools: [ChatToolDefinition] = [],
    capabilities: ResolvedModelCapabilities? = nil,
    promptCacheKey: String? = nil
  ) {
    self.model = model
    self.messages = messages
    self.options = options
    self.tools = tools
    self.capabilities = capabilities
    self.promptCacheKey = promptCacheKey
  }
}

public struct ProviderUsage: Codable, Sendable, Equatable {
  public var inputTokens: Int?
  public var outputTokens: Int?
  public var cachedInputTokens: Int?
  public var reasoningTokens: Int?
  /// Included in inputTokens; long writes are a subset of cacheWriteTokens.
  public var cacheWriteTokens: Int?
  public var longCacheWriteTokens: Int?
  public var hasUnpricedCharges: Bool?
  public var webSearchCount: Int?
  public init(
    inputTokens: Int? = nil, outputTokens: Int? = nil, cachedInputTokens: Int? = nil,
    reasoningTokens: Int? = nil,
    cacheWriteTokens: Int? = nil,
    longCacheWriteTokens: Int? = nil,
    hasUnpricedCharges: Bool? = nil,
    webSearchCount: Int? = nil
  ) {
    self.inputTokens = inputTokens
    self.outputTokens = outputTokens
    self.cachedInputTokens = cachedInputTokens
    self.reasoningTokens = reasoningTokens
    self.cacheWriteTokens = cacheWriteTokens
    self.longCacheWriteTokens = longCacheWriteTokens
    self.hasUnpricedCharges = hasUnpricedCharges
    self.webSearchCount = webSearchCount
  }
}

public struct ProviderResponse: Sendable, Equatable {
  public var id: String?
  public var text: String
  public var reasoning: String
  public var providerID: ProviderID
  public var accountID: ProviderAccountID
  public var modelID: ModelID
  public var finishReason: String?
  public var usage: ProviderUsage?
  public var metadata: [String: String]
  public var toolCalls: [ChatToolCall]
  public var toolContinuation: ProviderToolContinuation?
  public var citations: [ChatCitation]
  public var webSearches: [ChatWebSearchActivity]
  public init(
    id: String? = nil,
    text: String,
    reasoning: String = "",
    providerID: ProviderID,
    accountID: ProviderAccountID,
    modelID: ModelID,
    finishReason: String? = nil,
    usage: ProviderUsage? = nil,
    metadata: [String: String] = [:],
    toolCalls: [ChatToolCall] = [],
    toolContinuation: ProviderToolContinuation? = nil,
    citations: [ChatCitation] = [],
    webSearches: [ChatWebSearchActivity] = []
  ) {
    self.id = id
    self.text = text
    self.reasoning = reasoning
    self.providerID = providerID
    self.accountID = accountID
    self.modelID = modelID
    self.finishReason = finishReason
    self.usage = usage
    self.metadata = metadata
    self.toolCalls = toolCalls
    self.toolContinuation = toolContinuation
    self.citations = citations
    self.webSearches = webSearches
  }
}

public enum ProviderStreamEvent: Sendable, Equatable {
  case textDelta(String)
  case reasoningDelta(String)
  case webSearchActivity(ChatWebSearchActivity)
  case usage(ProviderUsage)
  case completed(ProviderResponse)
}

/// Describes what `ProviderModel.contextWindow` means for budgeting.
///
/// Some provider model-list APIs expose a combined input+output context length, while others
/// expose a dedicated maximum input-token count. Keeping the distinction explicit prevents the
/// context reducer from subtracting output capacity twice.
public enum ProviderContextWindowKind: String, Codable, Sendable, Hashable {
  case combined
  case inputOnly
}

public struct ProviderModel: Codable, Sendable, Hashable, Identifiable {
  public var providerID: ProviderID
  public var id: ModelID
  public var displayName: String
  public var contextWindow: Int?
  /// Optional for backward-compatible decoding of previously persisted provider workspaces.
  public var contextWindowKind: ProviderContextWindowKind?
  public var maxOutputTokens: Int?
  public var supportedParameters: Set<String>
  public var inputModalities: Set<String>
  public var outputModalities: Set<String>
  /// Absent on legacy workspaces. Legacy sets are hints, not exhaustive evidence.
  public var capabilityEvidence: ModelCapabilityEvidence?
  public var promptPricePerToken: String?
  public var completionPricePerToken: String?
  public var cachedInputPricePerToken: String?
  public var cacheWritePricePerToken: String?
  public var hasAdditionalPricingDimensions: Bool?
  /// Optional release or listing timestamp from the curated model catalog or
  /// live provider discovery (`created` / `created_at`). Absent on legacy
  /// workspaces and providers that do not expose release dates.
  public var releasedAt: Date?
  /// Legacy field: no longer written, decoded-and-dropped so old persisted
  /// workspaces and exports still decode.
  private var isSeed: Bool?

  public init(
    providerID: ProviderID,
    id: ModelID,
    displayName: String,
    contextWindow: Int? = nil,
    contextWindowKind: ProviderContextWindowKind? = nil,
    maxOutputTokens: Int? = nil,
    supportedParameters: Set<String> = [],
    inputModalities: Set<String> = ["text"],
    outputModalities: Set<String> = ["text"],
    promptPricePerToken: String? = nil,
    completionPricePerToken: String? = nil,
    capabilityEvidence: ModelCapabilityEvidence? = nil,
    cachedInputPricePerToken: String? = nil,
    cacheWritePricePerToken: String? = nil,
    hasAdditionalPricingDimensions: Bool? = nil,
    releasedAt: Date? = nil
  ) {
    self.providerID = providerID
    self.id = id
    self.displayName = displayName
    self.contextWindow = contextWindow
    self.contextWindowKind = contextWindowKind
    self.maxOutputTokens = maxOutputTokens
    self.supportedParameters = supportedParameters
    self.inputModalities = inputModalities
    self.outputModalities = outputModalities
    self.promptPricePerToken = promptPricePerToken
    self.completionPricePerToken = completionPricePerToken
    self.cachedInputPricePerToken = cachedInputPricePerToken
    self.cacheWritePricePerToken = cacheWritePricePerToken
    self.hasAdditionalPricingDimensions = hasAdditionalPricingDimensions
    self.capabilityEvidence = capabilityEvidence
    self.releasedAt = releasedAt
    self.isSeed = nil
  }

  /// Resolves the best available release date for sorting: curated catalog
  /// `releasedAt` takes precedence over live discovery timestamps so hosts that
  /// report listing time or omit dates stay cleanly ordered.
  public var effectiveReleasedAt: Date? {
    ModelCatalogRegistry.current?.releasedAt(providerID: providerID, modelID: id) ?? releasedAt
  }

  public var effectiveContextWindowKind: ProviderContextWindowKind {
    if let contextWindowKind { return contextWindowKind }

    // Older persisted records and native model-discovery responses do not yet carry this field.
    // Provider kind semantics now live in the kind spec; the rawValue switch remains only as a
    // decoding fallback for legacy records.
    switch providerID.rawValue {
    case "anthropic", "gemini": return .inputOnly
    default: return .combined
    }
  }
}

public enum ProviderModelReleaseDateParser {
  /// Minimum plausible epoch timestamp (2000-01-01T00:00:00Z). Filters out
  /// placeholder values like `0`, `1`, or `1000` returned by some hosts.
  private static let minimumPlausibleEpochSeconds: Double = 946_684_800
  /// Threshold above which an integer/float epoch is interpreted as milliseconds.
  private static let millisecondThreshold: Double = 1_000_000_000_000

  public static func parseCatalogDay(_ text: String) -> Date? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard trimmed.count == 10 else { return nil }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    formatter.isLenient = false
    guard let date = formatter.date(from: trimmed), formatter.string(from: date) == trimmed else {
      return nil
    }
    return date
  }

  public static func parseISO8601(_ text: String) -> Date? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }

    let withFractional = ISO8601DateFormatter()
    withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = withFractional.date(from: trimmed) {
      return date
    }

    let standard = ISO8601DateFormatter()
    standard.formatOptions = [.withInternetDateTime]
    if let date = standard.date(from: trimmed) {
      return date
    }

    return parseCatalogDay(trimmed)
  }

  public static func parseUnixTimestamp(_ raw: Double) -> Date? {
    guard raw.isFinite, raw > 0 else { return nil }
    let seconds = raw >= millisecondThreshold ? (raw / 1_000) : raw
    guard seconds >= minimumPlausibleEpochSeconds else { return nil }
    return Date(timeIntervalSince1970: seconds)
  }

  public static func parseUnixTimestamp(_ raw: Int) -> Date? {
    parseUnixTimestamp(Double(raw))
  }
}

public enum ProviderModelSortOrder: String, Codable, Sendable, Hashable, CaseIterable {
  case newest
  case name

  public static let storageKey = "byokchat.providers.modelSortOrder"
  public static let defaultOrder: Self = .newest

  public var title: String {
    switch self {
    case .newest: "Newest"
    case .name: "Name"
    }
  }

  /// Returns `true` only when the list contains multiple models and release
  /// dates actually vary across them, so undated or single-model lists omit
  /// a no-op sort toggle.
  public static func canSortByReleaseDate(_ models: [ProviderModel]) -> Bool {
    guard models.count > 1 else { return false }
    var hasDatedModel = false
    var firstDate: Date?
    var hasFirst = false
    for model in models {
      let date = model.effectiveReleasedAt
      if date != nil { hasDatedModel = true }
      if !hasFirst {
        firstDate = date
        hasFirst = true
      } else if date != firstDate, hasDatedModel {
        return true
      }
    }
    return false
  }

  public static func canSortByReleaseDate(_ records: [AccountModelRecord]) -> Bool {
    canSortByReleaseDate(records.map(\.model))
  }

  public func areInIncreasingOrder(_ lhs: ProviderModel, _ rhs: ProviderModel) -> Bool {
    switch self {
    case .newest:
      let lhsDate = lhs.effectiveReleasedAt
      let rhsDate = rhs.effectiveReleasedAt
      if lhsDate != rhsDate {
        switch (lhsDate, rhsDate) {
        case (let l?, let r?):
          return l > r
        case (_?, nil):
          return true
        case (nil, _?):
          return false
        case (nil, nil):
          break
        }
      }
      return compareByName(lhs, rhs)
    case .name:
      return compareByName(lhs, rhs)
    }
  }

  public func areInIncreasingOrder(
    _ lhs: AccountModelRecord,
    _ rhs: AccountModelRecord,
    prioritizeAvailability: Bool = false
  ) -> Bool {
    if lhs.isFavorite != rhs.isFavorite { return lhs.isFavorite }
    if prioritizeAvailability, lhs.isAvailable != rhs.isAvailable { return lhs.isAvailable }
    return areInIncreasingOrder(lhs.model, rhs.model)
  }

  private func compareByName(_ lhs: ProviderModel, _ rhs: ProviderModel) -> Bool {
    let nameOrder = lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName)
    if nameOrder != .orderedSame {
      return nameOrder == .orderedAscending
    }
    return lhs.id.rawValue.localizedCaseInsensitiveCompare(rhs.id.rawValue) == .orderedAscending
  }
}

public enum ProviderAPIFamily: String, Codable, Sendable {
  case openAIChatCompletions
  case openAIResponses
  case anthropicMessages
  case geminiGenerateContent

  /// Wire protocols selectable for `.openAICompatible` custom connections.
  public static var openAICompatibleFamilies: [ProviderAPIFamily] {
    [.openAIChatCompletions, .openAIResponses]
  }

  /// Normalizes any API family to one supported by `.openAICompatible` connections.
  public var normalizedOpenAICompatibleFamily: ProviderAPIFamily {
    self == .openAIResponses ? .openAIResponses : .openAIChatCompletions
  }

  /// Default endpoint path for `.openAICompatible` connections using this API family.
  public var defaultOpenAICompatiblePath: String {
    switch self {
    case .openAIResponses: "/responses"
    default: "/chat/completions"
    }
  }
}

public enum ProviderBehaviorID: String, Codable, Sendable {
  case meta, deepSeek, zAI, moonshot, minimax, qwen, mistral, groq, together, fireworks, openRouter, vercelAI, nvidia, anthropic, gemini, genericOpenAICompatible
}

public enum ProviderAuthentication: Codable, Sendable, Equatable {
  case bearer
  case header(name: String)
  case none
}

public struct ProviderDefinition: Codable, Sendable, Identifiable, Equatable {
  public var id: ProviderID
  public var displayName: String
  public var apiFamily: ProviderAPIFamily
  public var behavior: ProviderBehaviorID
  public var defaultBaseURL: URL
  public var chatCompletionsPath: String
  public var modelsPath: String?
  public var authentication: ProviderAuthentication
  public var seedModels: [ProviderModel]
  public var isBuiltIn: Bool
  /// The supported-provider kind this definition was derived from. Not
  /// persisted on custom definitions; derived views populate it for UI
  /// conditioning.
  public var kind: ProviderKind?
  public init(
    id: ProviderID,
    displayName: String,
    apiFamily: ProviderAPIFamily = .openAIChatCompletions,
    behavior: ProviderBehaviorID,
    defaultBaseURL: URL,
    chatCompletionsPath: String = "/chat/completions",
    modelsPath: String? = "/models",
    authentication: ProviderAuthentication = .bearer,
    seedModels: [ProviderModel] = [],
    isBuiltIn: Bool = false,
    kind: ProviderKind? = nil
  ) {
    self.id = id
    self.displayName = displayName
    self.apiFamily = apiFamily
    self.behavior = behavior
    self.defaultBaseURL = defaultBaseURL
    self.chatCompletionsPath = chatCompletionsPath
    self.modelsPath = modelsPath
    self.authentication = authentication
    self.seedModels = seedModels
    self.isBuiltIn = isBuiltIn
    self.kind = kind
  }
}

public struct ProviderAccount: Codable, Sendable, Identifiable, Equatable {
  /// Which supported provider this account talks to. Drives wire format, auth
  /// scheme, editor conditioning, and behavior across the app.
  public var kind: ProviderKind
  /// OpenAI-compatible-only configuration (folded in from custom provider
  /// definitions by migration, or set at creation). Nil for built-in kinds.
  public var apiFamily: ProviderAPIFamily?
  public var chatCompletionsPath: String?
  public var modelsPath: String?
  public var authChoice: ProviderAuthentication?
  public var seedModelIDs: [String]?
  public var id: ProviderAccountID
  public var providerID: ProviderID
  public var label: String
  public var baseURLOverride: URL?
  public var additionalHeaders: [String: String]
  public var metadata: [String: String]
  public var defaultModelID: ModelID?
  public var isEnabled: Bool
  public var createdAt: Date
  public var updatedAt: Date
  public init(
    kind: ProviderKind,
    id: ProviderAccountID = ProviderAccountID(rawValue: UUID().uuidString.lowercased()),
    providerID: ProviderID? = nil,
    label: String,
    apiFamily: ProviderAPIFamily? = nil,
    chatCompletionsPath: String? = nil,
    modelsPath: String? = nil,
    authChoice: ProviderAuthentication? = nil,
    seedModelIDs: [String]? = nil,
    baseURLOverride: URL? = nil,
    additionalHeaders: [String: String] = [:],
    metadata: [String: String] = [:],
    defaultModelID: ModelID? = nil,
    isEnabled: Bool = true,
    createdAt: Date = .now,
    updatedAt: Date = .now
  ) {
    self.kind = kind
    self.id = id
    self.providerID = providerID ?? kind.defaultProviderID ?? ProviderID(rawValue: id.rawValue)
    self.apiFamily = apiFamily
    self.chatCompletionsPath = chatCompletionsPath
    self.modelsPath = modelsPath
    self.authChoice = authChoice
    self.seedModelIDs = seedModelIDs
    self.label = label
    self.baseURLOverride = baseURLOverride
    self.additionalHeaders = additionalHeaders
    self.metadata = metadata
    self.defaultModelID = defaultModelID
    self.isEnabled = isEnabled
    self.createdAt = createdAt
    self.updatedAt = updatedAt
  }
}

extension ProviderAccount {
  /// Discovery rates belong to the endpoint and request configuration that
  /// produced them. Presentation-only edits do not change that context.
  func hasSamePricingContext(as other: ProviderAccount) -> Bool {
    id == other.id && kind == other.kind && providerID == other.providerID
      && apiFamily == other.apiFamily
      && baseURLOverride == other.baseURLOverride
      && chatCompletionsPath == other.chatCompletionsPath && modelsPath == other.modelsPath
      && authChoice == other.authChoice && additionalHeaders == other.additionalHeaders
      && metadata == other.metadata
  }
}

public struct ResolvedProviderAccount: Sendable, Equatable {
  public var kind: ProviderKind
  public var id: ProviderAccountID
  public var providerID: ProviderID
  public var label: String
  public var apiKey: String?
  public var baseURLOverride: URL?
  public var additionalHeaders: [String: String]
  public var metadata: [String: String]
  public var apiFamily: ProviderAPIFamily?
  public var chatCompletionsPath: String?
  public var modelsPath: String?
  public var authChoice: ProviderAuthentication?
  public var seedModelIDs: [String]?
  public init(
    kind: ProviderKind,
    id: ProviderAccountID,
    providerID: ProviderID,
    label: String,
    apiKey: String?,
    baseURLOverride: URL? = nil,
    additionalHeaders: [String: String] = [:],
    metadata: [String: String] = [:],
    apiFamily: ProviderAPIFamily? = nil,
    chatCompletionsPath: String? = nil,
    modelsPath: String? = nil,
    authChoice: ProviderAuthentication? = nil,
    seedModelIDs: [String]? = nil
  ) {
    self.kind = kind
    self.id = id
    self.providerID = providerID
    self.label = label
    self.apiKey = apiKey
    self.baseURLOverride = baseURLOverride
    self.additionalHeaders = additionalHeaders
    self.metadata = metadata
    self.apiFamily = apiFamily
    self.chatCompletionsPath = chatCompletionsPath
    self.modelsPath = modelsPath
    self.authChoice = authChoice
    self.seedModelIDs = seedModelIDs
  }
}
