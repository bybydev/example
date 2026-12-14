import Foundation

/// Reserved virtual identifiers for the built-in Starter Preview proxy target.
/// Starter Preview is never persisted as a user `ProviderAccount` and never
/// exported into `.byokchat` backups.
public enum StarterPreviewTarget {
  public static let providerID = ProviderID("starter-preview")
  public static let accountID = ProviderAccountID("starter-preview")
  public static let modelID = ModelID("starter-preview")
  public static let providerDisplayName = "BYOKCloud"
  public static let modelDisplayName = "Starter Preview"
  public static let displayName = "BYOKCloud"

  public static func isStarterAccount(_ accountID: ProviderAccountID) -> Bool {
    accountID == Self.accountID
  }

  public static func isStarterProvider(_ providerID: ProviderID) -> Bool {
    providerID == Self.providerID
  }

  public static func isStarterConversation(_ conversation: ChatConversation) -> Bool {
    isStarterAccount(conversation.accountID) || isStarterProvider(conversation.providerID)
  }

  public static func isStarterQuotaExhausted(_ message: ChatMessage) -> Bool {
    message.status == .failed && message.errorCode == "starterQuotaExhausted"
  }

  public static func isStarterFailure(_ message: ChatMessage) -> Bool {
    guard message.status == .failed else { return false }
    if let errorCode = message.errorCode,
      errorCode == "starterQuotaExhausted" || errorCode.hasPrefix("starterUnavailable(")
    {
      return true
    }
    return message.accountID.map(isStarterAccount) ?? false
  }

  /// Fixed text-only capability profile used by `ChatRuntime` and context
  /// budgeting when streaming through Starter Preview.
  public static var resolvedCapabilities: ResolvedModelCapabilities {
    ResolvedModelCapabilities(
      facts: [
        .textInput: .init(.supported, source: .adapter),
        .textOutput: .init(.supported, source: .adapter),
        .imageInput: .init(.unsupported, source: .adapter),
        .imageOutput: .init(.unsupported, source: .adapter),
        .audioInput: .init(.unsupported, source: .adapter),
        .audioOutput: .init(.unsupported, source: .adapter),
        .fileInput: .init(.unsupported, source: .adapter),
        .tools: .init(.unsupported, source: .adapter),
        .reasoning: .init(.unsupported, source: .adapter),
      ],
      reasoning: ModelReasoningControl(kind: .unsupported, source: .adapter),
      contextWindow: 8_192,
      contextWindowKind: .combined,
      maxOutputTokens: 2_048,
      contextWindowSource: .adapter,
      maxOutputTokensSource: .adapter
    )
  }
}

public struct StarterPreviewConfiguration: Sendable, Equatable {
  public static let defaultBaseURL = URL(string: "https://api.133043.xyz")!
  public static let defaultAppID = "byokchat"
  public static let defaultChatCompletionsPath = "/v1/chat/completions"
  public static let defaultStatusPath = "/v1/status"

  public var baseURL: URL
  public var appID: String
  public var appKey: String
  public var chatCompletionsPath: String
  public var statusPath: String
  public var appVersion: String?
  public var appBuild: String?
  public var maxMessages: Int
  public var maxInputChars: Int
  public var maxOutputTokens: Int

  public init(
    baseURL: URL = StarterPreviewConfiguration.defaultBaseURL,
    appID: String = StarterPreviewConfiguration.defaultAppID,
    appKey: String,
    chatCompletionsPath: String = StarterPreviewConfiguration.defaultChatCompletionsPath,
    statusPath: String = StarterPreviewConfiguration.defaultStatusPath,
    appVersion: String? = nil,
    appBuild: String? = nil,
    maxMessages: Int = 12,
    maxInputChars: Int = 12_000,
    maxOutputTokens: Int = 2_048
  ) {
    self.baseURL = baseURL
    self.appID = appID
    self.appKey = appKey
    self.chatCompletionsPath = chatCompletionsPath
    self.statusPath = statusPath
    self.appVersion = appVersion
    self.appBuild = appBuild
    self.maxMessages = max(1, maxMessages)
    self.maxInputChars = max(512, maxInputChars)
    self.maxOutputTokens = max(128, maxOutputTokens)
  }

  /// Reads Starter Preview configuration from `Info.plist` keys injected via
  /// build settings (`BYOKStarterProxyBaseURL`, `BYOKStarterAppID`,
  /// `BYOKStarterAppKey`). Returns `nil` when no valid app key is configured.
  public static func fromBundle(_ bundle: Bundle = .main) -> StarterPreviewConfiguration? {
    #if DEBUG
    let debugKey = normalizedInfoString(ProcessInfo.processInfo.environment["AI_PROXY_APP_KEY_BYOKCHAT"])
    let debugURL = normalizedInfoString(ProcessInfo.processInfo.environment["BYOK_STARTER_PROXY_URL"])
    let debugAppID = normalizedInfoString(ProcessInfo.processInfo.environment["BYOK_STARTER_APP_ID"])
    #else
    let debugKey: String? = nil
    let debugURL: String? = nil
    let debugAppID: String? = nil
    #endif

    guard
      let rawKey = debugKey
        ?? normalizedInfoString(bundle.object(forInfoDictionaryKey: "BYOKStarterAppKey")),
      rawKey.count >= 16
    else {
      return nil
    }

    let rawBaseURL = debugURL
      ?? normalizedInfoString(bundle.object(forInfoDictionaryKey: "BYOKStarterProxyBaseURL"))
    let baseURL: URL
    if let rawBaseURL, let parsed = URL(string: rawBaseURL), parsed.scheme?.lowercased() == "https",
      parsed.host != nil
    {
      baseURL = parsed
    } else {
      baseURL = defaultBaseURL
    }

    let appID = debugAppID
      ?? normalizedInfoString(bundle.object(forInfoDictionaryKey: "BYOKStarterAppID"))
      ?? defaultAppID
    let appVersion = normalizedInfoString(
      bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString")
    )
    let appBuild = normalizedInfoString(
      bundle.object(forInfoDictionaryKey: "CFBundleVersion")
    )

    return StarterPreviewConfiguration(
      baseURL: baseURL,
      appID: appID,
      appKey: rawKey,
      appVersion: appVersion,
      appBuild: appBuild
    )
  }

  private static func normalizedInfoString(_ value: Any?) -> String? {
    guard let string = value as? String else { return nil }
    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !trimmed.hasPrefix("$(") else { return nil }
    return trimmed
  }
}

public struct StarterPreviewQuota: Codable, Sendable, Equatable {
  public var limit: Int
  public var used: Int
  public var remaining: Int
  public var totalRemaining: Int
  public var period: String?

  public init(
    limit: Int,
    used: Int,
    remaining: Int,
    totalRemaining: Int? = nil,
    period: String? = "lifetime"
  ) {
    let clampedLimit = max(0, limit)
    let clampedRemaining = max(0, remaining)
    let clampedUsed = max(0, used)
    self.limit = clampedLimit
    self.used = clampedUsed
    self.remaining = clampedRemaining
    self.totalRemaining = max(0, totalRemaining ?? clampedRemaining)
    self.period = period
  }

  public var isExhausted: Bool {
    totalRemaining <= 0
  }
}

public enum StarterPreviewAvailability: Sendable, Equatable {
  case disabled
  case unknown
  case available(StarterPreviewQuota)
  case exhausted(StarterPreviewQuota)
  case unavailable(message: String)

  public var quota: StarterPreviewQuota? {
    switch self {
    case .available(let quota), .exhausted(let quota):
      return quota
    case .disabled, .unknown, .unavailable:
      return nil
    }
  }

  public var remainingMessages: Int? {
    quota?.totalRemaining
  }

  public var limitMessages: Int? {
    quota?.limit
  }

  public var isExhausted: Bool {
    if case .exhausted = self { return true }
    return false
  }

  /// True when Starter Preview can attempt a send (either explicitly available
  /// with remaining quota, or configured and not yet hydrated from `/v1/status`).
  public var canSend: Bool {
    switch self {
    case .unknown:
      return true
    case .available(let quota):
      return !quota.isExhausted
    case .disabled, .exhausted, .unavailable:
      return false
    }
  }

  public var isVisibleWhenUnconfigured: Bool {
    switch self {
    case .unknown, .available, .exhausted:
      return true
    case .disabled, .unavailable:
      return false
    }
  }

  public var badgeText: String {
    switch self {
    case .available(let quota):
      return "\(quota.totalRemaining) left"
    case .exhausted:
      return "0 left"
    case .unknown:
      return "Free"
    case .disabled, .unavailable:
      return "Unavailable"
    }
  }
}

public protocol StarterInstallationIDStore: Sendable {
  func loadOrCreateInstallationID() async throws -> String
}

public actor InMemoryStarterInstallationIDStore: StarterInstallationIDStore {
  private var installationID: String?

  public init(installationID: String? = nil) {
    self.installationID = installationID
  }

  public func loadOrCreateInstallationID() -> String {
    if let installationID, installationID.count >= 8 {
      return installationID
    }
    let created = UUID().uuidString.lowercased()
    installationID = created
    return created
  }
}

/// Persists the anonymous Starter Preview `X-Installation-ID` in `UserDefaults`
/// so it never triggers Keychain prompts or failures on signed or unsigned builds.
public actor UserDefaultsStarterInstallationIDStore: StarterInstallationIDStore {
  public static let defaultStorageKey = "byokchat.starter.installation_id.v1"

  private let suiteName: String?
  private let storageKey: String
  private var cachedID: String?

  public init(
    suiteName: String? = nil,
    storageKey: String = UserDefaultsStarterInstallationIDStore.defaultStorageKey
  ) {
    self.suiteName = suiteName
    self.storageKey = storageKey
  }

  public func loadOrCreateInstallationID() -> String {
    if let cachedID, cachedID.count >= 8 {
      return cachedID
    }
    let defaults = resolvedDefaults()
    if let existing = defaults.string(forKey: storageKey)?
      .trimmingCharacters(in: .whitespacesAndNewlines),
      existing.count >= 8
    {
      cachedID = existing
      return existing
    }
    let created = UUID().uuidString.lowercased()
    defaults.set(created, forKey: storageKey)
    cachedID = created
    return created
  }

  private func resolvedDefaults() -> UserDefaults {
    guard let suiteName, !suiteName.isEmpty else {
      return .standard
    }
    return UserDefaults(suiteName: suiteName) ?? .standard
  }
}

public struct StarterPreviewPromptSuggestion: Identifiable, Sendable, Equatable {
  public let id: String
  public let title: String
  public let subtitle: String
  public let systemImage: String
  public let prompt: String

  public init(
    id: String,
    title: String,
    subtitle: String,
    systemImage: String,
    prompt: String
  ) {
    self.id = id
    self.title = title
    self.subtitle = subtitle
    self.systemImage = systemImage
    self.prompt = prompt
  }

  public static let defaults: [StarterPreviewPromptSuggestion] = [
    .init(
      id: "code",
      title: "Write clean Swift code",
      subtitle: "Syntax highlighting & explanation",
      systemImage: "chevron.left.forwardslash.chevron.right",
      prompt: "Write a concise Swift async function that debounces search queries, and explain how task cancellation works."
    ),
    .init(
      id: "diagram",
      title: "Draw a Mermaid diagram",
      subtitle: "Live flowchart rendering",
      systemImage: "point.3.connected.trianglepath.dotted",
      prompt: "Create a clear Mermaid flowchart explaining OAuth 2.0 PKCE login on a mobile app."
    ),
    .init(
      id: "explain",
      title: "Compare & summarize",
      subtitle: "Tables, math, and key takeaways",
      systemImage: "text.alignleft",
      prompt: "Compare SQLite, Core Data, and SwiftData in a concise Markdown table with pros, cons, and best use cases."
    ),
  ]
}

public struct StarterProviderGuide: Identifiable, Sendable, Equatable {
  public var id: String { kind.rawValue }
  public let kind: ProviderKind
  public let badge: String
  public let summary: String
  public let keyURL: URL

  public init(kind: ProviderKind, badge: String, summary: String, keyURL: URL) {
    self.kind = kind
    self.badge = badge
    self.summary = summary
    self.keyURL = keyURL
  }

  /// Beginner-friendly providers with free tiers shown in the "Free to start"
  /// handoff when users add their first real provider.
  public static let freeToStart: [StarterProviderGuide] = [
    .init(
      kind: .gemini,
      badge: "Free tier",
      summary: "Fast Gemini models with a generous free AI Studio key.",
      keyURL: URL(string: "https://aistudio.google.com/apikey")!
    ),
    .init(
      kind: .groq,
      badge: "Free tier",
      summary: "Ultra-fast open models with instant free API access.",
      keyURL: URL(string: "https://console.groq.com/keys")!
    ),
    .init(
      kind: .openRouter,
      badge: "Free models",
      summary: "One key for hundreds of models, including free tiers.",
      keyURL: URL(string: "https://openrouter.ai/keys")!
    ),
  ]

  /// Direct API key management URL for built-in cloud providers.
  public static func keyURL(for kind: ProviderKind) -> URL? {
    switch kind {
    case .openai: URL(string: "https://platform.openai.com/api-keys")
    case .anthropic: URL(string: "https://console.anthropic.com/settings/keys")
    case .gemini: URL(string: "https://aistudio.google.com/apikey")
    case .xAI: URL(string: "https://console.x.ai")
    case .deepSeek: URL(string: "https://platform.deepseek.com/api_keys")
    case .openRouter: URL(string: "https://openrouter.ai/keys")
    case .groq: URL(string: "https://console.groq.com/keys")
    case .mistral: URL(string: "https://console.mistral.ai/api-keys")
    case .together: URL(string: "https://api.together.xyz/settings/api-keys")
    case .fireworks: URL(string: "https://fireworks.ai/account/api-keys")
    case .nvidia: URL(string: "https://build.nvidia.com")
    case .moonshot: URL(string: "https://platform.moonshot.ai/console/api-keys")
    case .qwen: URL(string: "https://dashscope.console.aliyun.com/apiKey")
    case .zAI: URL(string: "https://z.ai")
    case .minimax: URL(string: "https://platform.minimax.io")
    case .meta: URL(string: "https://llama.developer.meta.com")
    case .ollama, .lmStudio, .openAICompatible: nil
    }
  }
}
