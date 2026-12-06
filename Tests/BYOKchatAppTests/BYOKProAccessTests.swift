import AppFoundation
import Foundation
import Testing

@testable import BYOKchat

@Suite("BYOK Pro access")
struct BYOKProAccessTests {
  @Test("Free provider accounts stop at one")
  func providerAccountLimit() {
    #expect(BYOKProAccess.canCreateProviderAccount(currentCount: 0, hasPro: false))
    #expect(!BYOKProAccess.canCreateProviderAccount(currentCount: 1, hasPro: false))
    #expect(BYOKProAccess.canCreateProviderAccount(currentCount: 10, hasPro: true))
  }

  @Test("Free projects stop at one")
  func projectLimit() {
    #expect(BYOKProAccess.canCreateProject(currentCount: 0, hasPro: false))
    #expect(!BYOKProAccess.canCreateProject(currentCount: 1, hasPro: false))
    #expect(BYOKProAccess.canCreateProject(currentCount: 10, hasPro: true))
  }

  @Test("Free MCP servers stop at one")
  func mcpServerLimit() {
    #expect(BYOKProAccess.canCreateMCPServer(currentCount: 0, hasPro: false))
    #expect(!BYOKProAccess.canCreateMCPServer(currentCount: 1, hasPro: false))
    #expect(BYOKProAccess.canCreateMCPServer(currentCount: 10, hasPro: true))
  }

  @MainActor
  @Test("Aubergine, Daylight, and Midnight are free in order with Aubergine as default")
  func freeThemes() {
    #expect(BYOKchatThemes.catalog.themes.count == 14)
    #expect(BYOKchatThemes.catalog.themes.prefix(3).map(\.id) == ["aubergine", "daylight", "midnight"])
    #expect(BYOKchatThemes.catalog.freeThemes.map(\.id) == ["aubergine", "daylight", "midnight"])
    #expect(BYOKchatThemes.catalog.proThemes.count == 11)
    #expect(BYOKchatThemes.catalog.proThemes.map(\.id).contains("ember"))
    #expect(BYOKchatThemes.catalog.proThemes.map(\.id).contains("fjord"))
    #expect(BYOKchatThemes.catalog.proThemes.map(\.id).contains("glacier"))
    #expect(BYOKchatThemes.catalog.proThemes.map(\.id).contains("stone"))
    #expect(BYOKchatThemes.catalog.fallbackThemeID == "aubergine")
    #expect(BYOKProAccess.freeThemeCount == 3)
  }

  @MainActor
  @Test("Theme defaults and saved selections respect Free and Pro access")
  func aubergineDefaultAndThemeAccess() {
    let suite = "BYOKProAccessTests.aubergine.\(UUID().uuidString)"
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
    let store = UserDefaultsThemeStateStore(storageKey: "theme", suiteName: suite)
    let fresh = ThemeManager(
      catalog: BYOKchatThemes.catalog,
      stateStore: store,
      hasPro: false,
      previewBehavior: .disabled
    )
    #expect(fresh.effectiveTheme.id == "aubergine")

    for freeThemeID in ["aubergine", "daylight", "midnight"] {
      store.save(ThemeStoredState(
        selectedThemeID: freeThemeID,
        lastKnownHasPro: false,
        committedThemeID: freeThemeID
      ))
      let themes = ThemeManager(
        catalog: BYOKchatThemes.catalog,
        stateStore: store,
        hasPro: false,
        previewBehavior: .disabled
      )
      #expect(themes.effectiveTheme.id == freeThemeID)
    }

    for hasPro in [false, true] {
      store.save(ThemeStoredState(
        selectedThemeID: "paper",
        lastKnownHasPro: hasPro,
        committedThemeID: "paper"
      ))
      let themes = ThemeManager(
        catalog: BYOKchatThemes.catalog,
        stateStore: store,
        hasPro: hasPro,
        previewBehavior: .disabled
      )
      #expect(themes.effectiveTheme.id == (hasPro ? "paper" : "aubergine"))
    }
  }

  @Test("Feature comparison reflects analytics history and chat search entitlements")
  func comparisonRows() {
    #expect(BYOKProAccess.comparisonRows.count == 6)
    #expect(
      BYOKProAccess.comparisonRows.map(\.freeValue)
        == ["1", "1", "1", "Today", "Titles", "Basic"]
    )
    #expect(
      BYOKProAccess.comparisonRows.map(\.proValue)
        == ["Unlimited", "Unlimited", "Unlimited", "All date ranges", "Full text search", "All themes"]
    )
  }

  @MainActor
  @Test("Purchase manager provides all six features to Compare Plans and other Pro surfaces")
  func sharedPurchaseFeatureCatalog() {
    let manager = BYOKPurchaseStore().manager
    #expect(manager.features == BYOKProAccess.features)
    #expect(manager.features.map(\.id) == [
      "provider-accounts", "projects", "mcp-servers", "analytics-history", "chat-search", "themes",
    ])
    #expect(manager.features.map(\.freeValue) == ["1", "1", "1", "Today", "Titles", "Basic"])
    #expect(manager.features.map(\.proValue) == [
      "Unlimited", "Unlimited", "Unlimited", "All date ranges", "Full text search", "All themes",
    ])
    #expect(BYOKPurchaseStore.paywallConfiguration.features.isEmpty)
    #expect(BYOKProFeature.projects.upsellConfiguration.rows.isEmpty)
    #expect(BYOKProFeature.chatSearch.upsellConfiguration.rows.isEmpty)
    #expect(!BYOKProAccess.canUseFullTextSearch(hasPro: false))
    #expect(BYOKProAccess.canUseFullTextSearch(hasPro: true))
    #expect(BYOKPurchaseStore.websiteURL.absoluteString == "https://byok.pro/")
    #expect(BYOKPurchaseStore.contactURL.absoluteString == "https://byok.pro/contact")
    #expect(BYOKPurchaseStore.privacyURL.absoluteString == "https://byok.pro/privacy")
    #expect(BYOKPurchaseStore.termsURL.absoluteString == "https://byok.pro/terms")
    #expect(BYOKPurchaseStore.paywallConfiguration.privacyURL == BYOKPurchaseStore.privacyURL)
    #expect(BYOKPurchaseStore.paywallConfiguration.termsURL == BYOKPurchaseStore.termsURL)
  }

  @Test("Free analytics always resolves to today even with a stale historical selection")
  func freeAnalyticsRange() {
    for range in UsageRange.allCases {
      #expect(range.accessible(hasPro: false) == .today)
      #expect(range.accessible(hasPro: true) == range)
      #expect(range.requiresPro == (range != .today))
    }
  }

  @Test("A stale All selection cannot access yesterday after entitlement expires")
  func analyticsDateBoundary() {
    let reference = Date(timeIntervalSince1970: 1_760_000_000)
    let freeRange = UsageRange.all.accessible(hasPro: false)
    #expect(freeRange.startDate(reference: reference) == Calendar.current.startOfDay(for: reference))
    #expect(UsageRange.all.accessible(hasPro: true).startDate(reference: reference) == nil)
  }
}
