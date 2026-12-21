import UIKit
import XCTest

final class BYOKchatScreenshotTests: XCTestCase {
  private var app: XCUIApplication!

  private var themeID: String {
    let raw = ProcessInfo.processInfo.environment["SCREENSHOT_THEME"]?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    return (raw?.isEmpty == false ? raw : nil) ?? "midnight"
  }

  private var presetID: String {
    let raw = ProcessInfo.processInfo.environment["SCREENSHOT_PRESET"]?
      .trimmingCharacters(in: .whitespacesAndNewlines)
    return (raw?.isEmpty == false ? raw : nil) ?? "showcase"
  }

  private var targetOrientation: UIDeviceOrientation {
    let raw = ProcessInfo.processInfo.environment["SCREENSHOT_ORIENTATION"]?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    return raw == "landscape" ? .landscapeLeft : .portrait
  }

  private var targetScreen: String {
    let raw = ProcessInfo.processInfo.environment["SCREENSHOT_SCREEN"]?
      .trimmingCharacters(in: .whitespacesAndNewlines)
      .lowercased()
    return raw == "inner" ? "inner" : "outer"
  }

  override func setUpWithError() throws {
    continueAfterFailure = false
    app = XCUIApplication()
  }

  override func tearDownWithError() throws {
    app?.terminate()
  }

  /// Captures screens 01–15 inside a single seeded app launch so CI does not
  /// pay 15x cold-boot, seeding, and simulator teardown overhead.
  func test01ShowcaseScreenshots() throws {
    launchSeededApp(openPaywall: false)

    // 06_Model_Picker
    openModelPicker()
    assertExists(app.navigationBars["Model"], timeout: 8, context: "06_Model_Picker")
    capture("06_Model_Picker")
    dismissTopSheet(preferredLabel: "Done")

    // 14_Sidebar
    openSidebar()
    capture("14_Sidebar")

    // 01_Chat_Hero (sidebar is already open)
    tapChatInOpenSidebar(title: "API gateway caching strategy", expectedContent: "Caching rollout plan")
    capture("01_Chat_Hero")

    // 12_Message_Info
    let moreButton = app.buttons["More"].firstMatch
    ensureElementVisible(moreButton, scrollDownFirst: true)
    assertExists(moreButton, timeout: 6, context: "12_Message_Info More button")
    moreButton.tap()
    let infoButton = app.buttons["Message Info"]
    assertExists(infoButton, timeout: 6, context: "12_Message_Info menu item")
    infoButton.tap()
    assertExists(app.navigationBars["Message Info"], timeout: 8, context: "12_Message_Info")
    assertExists(app.staticTexts["Usage"], timeout: 6, context: "12_Message_Info Usage")
    capture("12_Message_Info")
    dismissTopSheet(preferredLabel: "Done")

    // 07_Chat_Tools (opened from composer '+' menu)
    let composerOptions = app.buttons["Add attachment or prompt"]
    assertExists(composerOptions, timeout: 6, context: "07_Chat_Tools composer options")
    composerOptions.tap()
    let toolsButton = app.buttons.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Tools")
    ).firstMatch
    assertExists(toolsButton, timeout: 6, context: "07_Chat_Tools menu item")
    toolsButton.tap()
    assertExists(app.navigationBars["Tools"], timeout: 8, context: "07_Chat_Tools")
    capture("07_Chat_Tools")
    dismissTopSheet(preferredLabel: "Done")

    // 02_Chat_Timeline_Search (expanded Reasoning + Web Search + Tool timeline & Sources)
    openSidebar()
    tapChatInOpenSidebar(
      title: "Swift 6.2 concurrency migration",
      expectedContent: "Recommended migration steps"
    )
    let timelineToggle = app.buttons.matching(
      NSPredicate(format: "label BEGINSWITH %@", "Thought for")
    ).firstMatch
    ensureElementVisible(timelineToggle, scrollDownFirst: false)
    assertExists(timelineToggle, timeout: 6, context: "02_Chat_Timeline_Search timeline toggle")
    timelineToggle.tap()
    assertTextOrButtonContaining("Searched", timeout: 6, context: "02_Chat_Timeline_Search web search")
    assertTextOrButtonContaining("Sources", timeout: 6, context: "02_Chat_Timeline_Search Sources")
    capture("02_Chat_Timeline_Search")

    // 03_Chat_RichRender
    openSidebar()
    tapChatInOpenSidebar(title: "Direct BYOK request architecture", expectedContent: "Direct request flow")
    sleep(1)
    capture("03_Chat_RichRender")

    // 04_Providers
    openSidebar()
    tapSidebarDestination("AI Providers")
    assertExists(app.navigationBars["AI Providers"], timeout: 8, context: "04_Providers")
    assertTextOrButtonContaining("Anthropic", timeout: 6, context: "04_Providers Anthropic")
    capture("04_Providers")

    // 05_Providers_Catalog
    let addConnection = app.buttons["Add Connection"]
    assertExists(addConnection, timeout: 6, context: "05_Providers_Catalog Add Connection")
    addConnection.tap()
    assertExists(app.navigationBars["Connect Provider"], timeout: 8, context: "05_Providers_Catalog")
    assertTextOrButtonContaining("Anthropic", timeout: 6, context: "05_Providers_Catalog Anthropic")
    capture("05_Providers_Catalog")
    dismissTopSheet(preferredLabel: "Close")

    // 11_MCP_Servers
    openSidebar()
    tapSidebarDestination("MCP Servers")
    assertExists(app.navigationBars["MCP Servers"], timeout: 8, context: "11_MCP_Servers")
    assertTextOrButtonContaining("GitHub", timeout: 6, context: "11_MCP_Servers GitHub")
    capture("11_MCP_Servers")

    // 13_Projects_List
    openSidebar()
    tapSidebarDestination("Projects")
    let launchProject = buttonContaining("Product Launch")
    assertExists(launchProject, timeout: 8, context: "13_Projects_List Product Launch")
    assertTextOrButtonContaining("Core Architecture", timeout: 4, context: "13_Projects_List Core Architecture")
    capture("13_Projects_List")

    // 08_Project_Detail
    launchProject.tap()
    assertExists(app.navigationBars["Product Launch"], timeout: 8, context: "08_Project_Detail")
    capture("08_Project_Detail")
    navigateBackIfNeeded()

    // 09_Analytics
    openSidebar()
    tapSidebarDestination("Analytics")
    assertExists(app.navigationBars["Analytics"], timeout: 8, context: "09_Analytics")
    let thirtyDays = app.buttons["30D"]
    assertExists(thirtyDays, timeout: 6, context: "09_Analytics 30D segment")
    thirtyDays.tap()
    assertExists(
      app.buttons["Analytics date range, 30D"],
      timeout: 6,
      context: "09_Analytics 30D selected"
    )
    waitForAbsence(
      staticTextContaining("Loading usage and spend"),
      timeout: 8
    )
    assertTextOrButtonContaining("Reliability", timeout: 8, context: "09_Analytics Reliability")
    sleep(1)
    capture("09_Analytics")

    // 15_Library
    openSidebar()
    tapSidebarDestination("Library")
    assertTextOrButtonContaining("latency-benchmark.png", timeout: 8, context: "15_Library")
    sleep(1)
    capture("15_Library")

    // 10_Settings_Themes
    openSidebar()
    let settings = app.buttons["Settings"]
    assertExists(settings, timeout: 6, context: "10_Settings_Themes button")
    settings.tap()
    assertExists(app.navigationBars["Settings"], timeout: 8, context: "10_Settings_Themes")
    assertExists(app.staticTexts["Appearance"], timeout: 8, context: "10_Settings_Themes Appearance")
    capture("10_Settings_Themes")
  }

  /// Launches directly into the full Paywall sheet while keeping the selected theme.
  func test02PaywallScreenshot() throws {
    launchSeededApp(openPaywall: true)
    assertExists(
      staticTextContaining("Choose the plan that fits you"),
      timeout: 15,
      context: "16_Paywall"
    )
    assertTextOrButtonContaining("Monthly", timeout: 6, context: "16_Paywall Monthly")
    capture("16_Paywall")
  }

  // MARK: - Helpers

  private func launchSeededApp(openPaywall: Bool) {
    configureFoldableScreenIfNeeded()
    XCUIDevice.shared.orientation = targetOrientation

    var arguments = [
      "-BYOKSeedPreset", presetID,
      "-BYOKSeedTheme", themeID,
      "-BYOKSeedPro", "true",
      "-BYOKDisableAnalytics",
      "-BYOKDisableAnimations",
      "-AppleLanguages", "(en)",
      "-AppleLocale", "en_US",
    ]
    if openPaywall {
      arguments.append("-BYOKOpenPaywall")
    }

    app.launchArguments = arguments
    app.launch()

    if XCUIDevice.shared.orientation != targetOrientation {
      XCUIDevice.shared.orientation = targetOrientation
    }

    if !openPaywall {
      assertExists(app.staticTexts["How can I help?"], timeout: 15, context: "waitForHome")
    }
  }

  /// Controls the foldable hinge on iPhone Duo (Xcode 27.3+ `XCUIDevice.hinge`
  /// / `XCUIHinge.angle`) via runtime Objective-C selectors so the test target
  /// compiles cleanly on both Xcode 26 and Xcode 27 SDKs.
  private func configureFoldableScreenIfNeeded() {
    let wantsInner = targetScreen == "inner"
    let targetAngle = wantsInner ? Double.pi : 0.0
    let hingeSelector = NSSelectorFromString("hinge")
    let setAngleSelector = NSSelectorFromString("setAngle:")

    if XCUIDevice.shared.responds(to: hingeSelector),
       let hinge = XCUIDevice.shared.value(forKey: "hinge") as? NSObject,
       hinge.responds(to: setAngleSelector)
    {
      hinge.setValue(NSNumber(value: targetAngle), forKey: "angle")
      usleep(500_000)
      return
    }

    if wantsInner {
      XCTFail(
        "iPhone Duo inner screen capture requires Xcode 27.3+ (XCUIDevice.hinge / XCUIHinge is unavailable on this Xcode or simulator runtime)."
      )
    }
  }

  private func openSidebar() {
    let sidebar = app.buttons["Open sidebar"]
    assertExists(sidebar, timeout: 8, context: "Open sidebar")
    sidebar.tap()
    assertExists(app.buttons["AI Providers"], timeout: 6, context: "Sidebar AI Providers")
    assertExists(app.buttons["API gateway caching strategy"], timeout: 6, context: "Sidebar hero chat")
  }

  private func tapSidebarDestination(_ title: String) {
    let button = app.buttons[title]
    if !button.isHittable {
      app.scrollViews.firstMatch.swipeUp()
    }
    assertExists(button, timeout: 6, context: "Sidebar destination \(title)")
    button.tap()
  }

  private func tapChatInOpenSidebar(title: String, expectedContent: String) {
    let conversation = app.buttons[title]
    if !conversation.isHittable {
      app.scrollViews.firstMatch.swipeUp()
    }
    assertExists(conversation, timeout: 6, context: "Sidebar chat \(title)")
    conversation.tap()

    let heading = app.staticTexts.matching(
      NSPredicate(format: "label CONTAINS[c] %@", expectedContent)
    ).firstMatch
    assertExists(heading, timeout: 10, context: "Chat content \(expectedContent)")
  }

  private func openModelPicker() {
    let messageField = app.textViews["Message"].exists
      ? app.textViews["Message"]
      : app.textFields["Message"]
    assertExists(messageField, timeout: 6, context: "Message composer field")
    messageField.tap()

    let targetButton = app.buttons["Model and reasoning"]
    assertExists(targetButton, timeout: 6, context: "Model and reasoning button")
    targetButton.tap()
  }

  private func dismissTopSheet(preferredLabel: String? = nil) {
    let defaultLabels = ["Done", "Close", "Cancel"]
    let labels = preferredLabel.map { preferred in
      [preferred] + defaultLabels.filter { $0 != preferred }
    } ?? defaultLabels

    for label in labels {
      let button = app.buttons[label].firstMatch
      if button.exists && button.isHittable {
        button.tap()
        usleep(250_000)
        return
      }
    }
    app.swipeDown()
    usleep(250_000)
  }

  private func navigateBackIfNeeded() {
    let sidebar = app.buttons["Open sidebar"]
    if sidebar.exists { return }

    // On iOS 27 (Liquid Glass / iPhone Duo), floating navigation bar buttons
    // are exposed directly under `app.buttons` rather than inside
    // `app.navigationBars.buttons`, so check `app.buttons` first.
    let candidates: [XCUIElement] = [
      app.buttons["BackButton"].firstMatch,
      app.buttons["Back"].firstMatch,
      app.navigationBars.buttons["BackButton"].firstMatch,
      app.navigationBars.buttons["Back"].firstMatch,
      app.navigationBars.buttons.element(boundBy: 0),
    ]

    for back in candidates {
      if back.exists && back.isHittable {
        back.tap()
        if sidebar.waitForExistence(timeout: 3) {
          return
        }
      }
    }

    // Fallback to native interactive pop edge-swipe if the back button label
    // or hierarchy changed on a newer OS runtime.
    let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
    let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
    start.press(forDuration: 0.05, thenDragTo: end)
    _ = sidebar.waitForExistence(timeout: 3)
  }

  private func ensureElementVisible(_ element: XCUIElement, scrollDownFirst: Bool) {
    guard !element.isHittable else { return }
    let container = app.collectionViews.firstMatch.exists
      ? app.collectionViews.firstMatch
      : app.tables.firstMatch
    guard container.exists else { return }

    for _ in 0..<4 {
      if element.exists && element.isHittable { return }
      if scrollDownFirst {
        container.swipeUp()
      } else {
        container.swipeDown()
      }
    }
    for _ in 0..<4 {
      if element.exists && element.isHittable { return }
      if scrollDownFirst {
        container.swipeDown()
      } else {
        container.swipeUp()
      }
    }
  }

  private func staticTextContaining(_ text: String) -> XCUIElement {
    app.staticTexts.matching(
      NSPredicate(format: "label CONTAINS[c] %@", text)
    ).firstMatch
  }

  private func buttonContaining(_ text: String) -> XCUIElement {
    app.buttons.matching(
      NSPredicate(format: "label CONTAINS[c] %@", text)
    ).firstMatch
  }

  private func waitForAbsence(_ element: XCUIElement, timeout: TimeInterval) {
    let deadline = Date().addingTimeInterval(timeout)
    while Date() < deadline {
      if !element.exists { return }
      RunLoop.current.run(until: Date().addingTimeInterval(0.2))
    }
  }

  /// Avoids `app.descendants(matching: .any)` which can stall `testmanagerd`
  /// snapshot queries on iOS 27 (`iPhone Duo`), checking only typed
  /// `staticTexts` and `buttons` queries instead.
  private func assertTextOrButtonContaining(
    _ text: String,
    timeout: TimeInterval,
    context: String,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    let deadline = Date().addingTimeInterval(timeout)
    let textElement = staticTextContaining(text)
    let buttonElement = buttonContaining(text)

    while Date() < deadline {
      if textElement.exists || buttonElement.exists {
        return
      }
      RunLoop.current.run(until: Date().addingTimeInterval(0.25))
    }

    XCTFail(
      "[\(context)] Expected text or button containing '\(text)' did not appear. Visible screen: \(visibleScreenSummary())",
      file: file,
      line: line
    )
  }

  private func assertExists(
    _ element: XCUIElement,
    timeout: TimeInterval,
    context: String,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    XCTAssertTrue(
      element.waitForExistence(timeout: timeout),
      "[\(context)] Expected element did not appear. Visible screen: \(visibleScreenSummary())",
      file: file,
      line: line
    )
  }

  private func visibleScreenSummary() -> String {
    let navTitles = app.navigationBars.allElementsBoundByIndex
      .map { $0.identifier }
      .filter { !$0.isEmpty }
    let buttons = app.buttons.allElementsBoundByIndex
      .prefix(10)
      .map { $0.label.isEmpty ? $0.identifier : $0.label }
      .filter { !$0.isEmpty }
    let texts = app.staticTexts.allElementsBoundByIndex
      .prefix(12)
      .map { $0.label }
      .filter { !$0.isEmpty }
    return "navBars=\(navTitles), buttons=\(buttons), staticTexts=\(texts)"
  }

  private func capture(_ name: String) {
    usleep(300_000)
    let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
    attachment.name = name
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
