#if DEBUG
import Foundation
import Testing

@testable import BYOKchatProviderCore

@Suite("Shared BYOK Seed Fixtures")
struct BYOKSeedFixturesTests {
  @Test("All-in-one renderer conversation covers every renderer subsystem with balanced fences and valid citation offsets")
  func rendererAllInOneCoverageAndIntegrity() {
    let now = Date(timeIntervalSince1970: 1_781_500_000)
    let spec = BYOKSeedFixtures.rendererAllInOneConversation(referenceDate: now)
    #expect(spec.turns.count == 10)

    let allAnswers = spec.turns.map(\.answer).joined(separator: "\n\n")
    #expect(allAnswers.contains("# Q2 Engineering & AI Briefing"))
    #expect(allAnswers.contains("###### Design Principle"))
    #expect(allAnswers.contains("*   **Microsoft Cloud Service Outage**"))
    #expect(allAnswers.contains("11. Sign off"))
    #expect(allAnswers.contains("- [x] "))
    #expect(allAnswers.contains("- [ ] "))
    #expect(allAnswers.contains("```swift"))
    #expect(allAnswers.contains("```typescript"))
    #expect(allAnswers.contains("```diff"))
    #expect(allAnswers.contains("```html"))
    #expect(allAnswers.contains("```svg"))
    #expect(allAnswers.contains("```mermaid"))
    #expect(allAnswers.contains("$$C_{\\text{turn}}"))
    #expect(allAnswers.contains("\\begin{aligned}"))
    #expect(allAnswers.contains("> [!NOTE]"))
    #expect(allAnswers.contains("> [!TIP]"))
    #expect(allAnswers.contains("> [!IMPORTANT]"))
    #expect(allAnswers.contains("> [!WARNING]"))
    #expect(allAnswers.contains("> [!CAUTION]"))
    #expect(allAnswers.contains("<details>"))
    #expect(allAnswers.contains("[^1]:"))
    #expect(allAnswers.contains("data:image/png;base64,"))

    #expect(spec.turns.contains { $0.outcome == .cancelled })
    #expect(spec.turns.contains {
      if case .failed = $0.outcome { return true }
      return false
    })
    #expect(spec.turns.contains { !$0.toolRounds.isEmpty })
    #expect(spec.turns.contains { !$0.reasoning.isEmpty })

    for turn in spec.turns {
      let fenceCount = turn.answer
        .components(separatedBy: .newlines)
        .filter { $0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }
        .count
      #expect(fenceCount.isMultiple(of: 2), "Unbalanced code fence in turn: \(turn.prompt)")

      for citation in turn.citations {
        if let endIndex = citation.endIndex {
          #expect(endIndex > 0 && endIndex <= turn.answer.utf16.count)
          #expect(ChatCitationOffsets.resolvedInsertionIndex(for: citation, in: turn.answer) != nil)
        }
      }
    }
  }

  @Test("Shared catalog provides realistic multi-item conversations, projects, library files, MCP servers, and 14-day telemetry")
  func sharedWorkspaceCatalogCompleteness() {
    let now = Date(timeIntervalSince1970: 1_781_500_000)
    let conversations = BYOKSeedFixtures.allConversations(referenceDate: now)
    let projects = BYOKSeedFixtures.projects
    let libraryFiles = BYOKSeedFixtures.libraryFiles
    let mcpServers = BYOKSeedFixtures.mcpServers

    #expect(conversations.count == 6)
    #expect(conversations.contains { $0.title == BYOKSeedFixtures.markdownTortureTestTitle })
    #expect(BYOKSeedFixtures.minimalConversations(referenceDate: now).count == 2)
    #expect(BYOKSeedFixtures.SeedMode.allCases == [.append, .resetAndSeed])
    #expect(BYOKSeedFixtures.SeedSelection(
      includeConversations: false,
      includeProjects: false,
      includeLibrary: false,
      includeTelemetry: false,
      includeMCPServers: false
    ).isEmpty)
    #expect(projects.count == 4)
    #expect(libraryFiles.count == 5)
    #expect(mcpServers.count == 3)

    let projectKeys = Set(projects.map(\.key))
    for conversation in conversations {
      if let key = conversation.projectKey {
        #expect(projectKeys.contains(key))
      }
    }

    let materialized = BYOKSeedFixtures.makeChatConversation(
      from: conversations[0],
      id: BYOKSeedFixtures.rendererAllInOneConversationID,
      providerID: BuiltInProviders.anthropicID,
      accountID: ProviderAccountID(rawValue: "seed-account-anthropic"),
      modelID: "claude-sonnet-4-5",
      baseDate: now.addingTimeInterval(-3_600)
    )
    #expect(materialized.messages.count == conversations[0].turns.count * 2)
    #expect(materialized.messages.contains { $0.status == .cancelled })
    #expect(materialized.messages.contains { $0.status == .failed })

    let telemetry = BYOKSeedFixtures.telemetryEvents(
      referenceDate: now,
      conversationIDs: [BYOKSeedFixtures.rendererAllInOneConversationID],
      primaryProviderID: BuiltInProviders.anthropicID,
      primaryAccountID: ProviderAccountID(rawValue: "seed-account-anthropic"),
      primaryModelID: "claude-sonnet-4-5"
    )
    #expect(telemetry.count > 40)
    #expect(telemetry.contains { $0.category == .chat && $0.name == .chatTurnCompleted })
    #expect(telemetry.contains { $0.category == .mcp && $0.name == .mcpRequestCompleted })
    #expect(telemetry.contains { $0.category == .provider && $0.name == .providerRequestFailed })
  }
}
#endif
