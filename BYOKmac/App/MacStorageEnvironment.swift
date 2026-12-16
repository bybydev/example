import BYOKchatProviderCore
import Foundation

enum MacStorageEnvironment {
  static var current: BYOKStorageEnvironment {
    let fileManager = FileManager.default
    let applicationSupport = fileManager.urls(
      for: .applicationSupportDirectory,
      in: .userDomainMask
    ).first ?? fileManager.temporaryDirectory
    let root = applicationSupport.appendingPathComponent("BYOKchat", isDirectory: true)
    let telemetryNamespace = Bundle.main.bundleIdentifier ?? "com.hoangbkit.byokchat"

    return BYOKStorageEnvironment(
      rootDirectory: root,
      userDefaultsSuiteName: nil,
      credentialService: "com.hoangbkit.byokchat.credentials",
      mcpCredentialService: "com.hoangbkit.byokchat.mcp.credentials",
      telemetryDirectory: applicationSupport
        .appendingPathComponent(telemetryNamespace, isDirectory: true)
        .appendingPathComponent("Telemetry", isDirectory: true)
    )
  }
}

typealias MacStorageResetResult = BYOKStorageResetResult

enum MacStorageRecovery {
  private static let recoveryPrefix = BYOKStorageBootstrap.defaultRecoveryPrefix
  private static let maximumRecoveryCopies = BYOKStorageBootstrap.defaultMaxRecoveryCopies

  /// Moves the current local workspace beside Application Support rather than
  /// deleting it. A fresh workspace is recreated at the original path so the
  /// app can start again while the previous bytes remain available for manual
  /// recovery. Keychain credentials and telemetry are intentionally untouched.
  static func moveWorkspaceAside(environment: BYOKStorageEnvironment) async throws -> URL? {
    try await BYOKStorageBootstrap.moveWorkspaceAside(
      environment: environment,
      prefix: recoveryPrefix,
      maxCopies: maximumRecoveryCopies
    )
  }

  static func latestRecoveryBackup(environment: BYOKStorageEnvironment) async -> URL? {
    await BYOKStorageBootstrap.latestRecoveryBackup(
      environment: environment,
      prefix: recoveryPrefix
    )
  }

  /// Full user-requested reset. Workspace bytes are moved aside first. Secret
  /// cleanup is best-effort after that point so the app can always restart into
  /// the fresh workspace even if Keychain or telemetry cleanup reports a problem.
  static func resetApplicationDataKeepingBackup(
    environment: BYOKStorageEnvironment,
    telemetryRecorder: TelemetryRecorder? = nil
  ) async throws -> MacStorageResetResult {
    try await BYOKStorageBootstrap.resetWorkspace(
      environment: environment,
      telemetryRecorder: telemetryRecorder,
      backupPolicy: .moveAside(prefix: recoveryPrefix, maxCopies: maximumRecoveryCopies)
    )
  }
}
