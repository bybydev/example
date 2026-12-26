import Foundation

/// Compile-time global feature flags shared across `BYOKchatProviderCore`, iOS, and macOS.
///
/// Flip defaults here before compiling, or override with Swift active compilation
/// conditions (e.g. `-DBYOK_DISABLE_DATE_CONTEXT`) without editing source.
public enum BYOKFeatureFlags {
  /// Injects the current local calendar date and timezone (without clock time,
  /// preserving prompt caching) into the system prompt at request-build time.
  public static let injectCurrentDateContext: Bool = {
    #if BYOK_DISABLE_DATE_CONTEXT
      false
    #else
      true
    #endif
  }()

  /// Exposes the sandboxed local `run_js` tool (`JavaScriptCore`) on tool-capable models.
  public static let builtInRunJS: Bool = {
    #if BYOK_DISABLE_RUN_JS
      false
    #else
      true
    #endif
  }()

  /// Enables Unified Memory (Saved Memories + Pro Reference Past Chats) across Core, iOS, and macOS.
  public static let memory: Bool = {
    #if BYOK_DISABLE_MEMORY
      false
    #else
      true
    #endif
  }()
}
