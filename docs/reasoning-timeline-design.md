# Reasoning & Tool-Call Timeline Design (iOS & macOS)

> **Status:** Locked design decision (applies to both **iOS** and **macOS**).
>
> **Rule for agents:** When touching the reasoning / assistant activity / tool-call timeline, you **must not** break or alter this design. If you believe a layout, hierarchy, icon, animation, or visual change is needed, **stop, raise the concern with the user, and ask for explicit permission before changing it.**

---

## Visual Layout (ASCII)

### 1. Collapsed (default)
```text
🧠 Thought for 6s · 2 tool calls >
```

### 2. Top-level expanded (strictly 1 compact line per sub-item)
```text
🧠 Thought for 6s · 2 tool calls v
|  🧠 Thought >
|  🔧 GitHub · Search Code >
|  🔧 mcp_seedmcpl_list_release_blockers_92... >
|  🧠 Thought >
```

### 3. Sub-item expanded (nested vertical left line appears)
```text
🧠 Thought for 6s · 2 tool calls v
|  🧠 Thought v  [copy] [expand]
|  |  Inspect ConversationShardPersistence before
|  |  summarizing storage guarantees.
|  🔧 GitHub · Search Code v  [expand]
|  |  Let me check atomic shard writes in the storage layer first.
|  |  ARGUMENTS
|  |  { "query": "ConversationShardPersistence atomic" }
|  |  RESULT
|  |  { "matches": 3 }
|  🔧 mcp_seedmcpl_list_release_blockers_92... >
|  🧠 Thought >
```

### 4. Failed / waiting-for-approval state (subtle inline orange — no pill badges)
```text
🔧 Thought for 4s · 1 tool call (1 failed) v
|  🔧 GitHub · Search Code  ⚠ Failed >
```
- Icon, inline status text, and vertical guide line are tinted orange on failure or when waiting for approval.
- Summary failure note uses plain inline `(N failed)` (no capsule/pill badge).

### 5. Live streaming activity
- Active tool calls, approval waits, and web searches unify into the single top-level activity line while streaming (e.g. `Running <tool>…`, `Waiting for approval · <tool>`, `Searching “<query>”…`) rather than rendering as separate stacked cards below the message.

---

## Non-Negotiable Design Invariants

1. **Trailing chevron (`>` / `v`) sits right next to the title/status text.**
   - Never add `Spacer()` or `.frame(maxWidth: .infinity)` to push the chevron to the far right edge.
2. **Strictly one compact line per collapsed sub-item.**
   - No truncated preview text next to collapsed `Thought` rows.
   - No argument preview lines (second line or inline chips) on collapsed tool call rows.
   - No loose multi-line intermediate narration paragraphs sitting between tool call rows; attach round notes (`round.assistantText`) to the round's first tool call and show them inside its expanded details above `ARGUMENTS` (only emit standalone narration if a round has no tool calls).
3. **Every expanded sub-item renders its own `2pt` vertical left guide line.**
   - Both the outer timeline wrapper and every expanded child (`Thought`, running tool call, completed tool call) keep `.padding(.leading, 12)` and a `2pt` rounded left guide bar (`cornerRadius: 1.5`), tinted orange on failure/waiting. Never suppress nested vertical lines when embedded inside a timeline.
4. **No capsule/pill badges for failure or approval states.**
   - Keep the understated style: orange icon, plain inline orange text (`(N failed)`, `⚠ Failed`, `· Waiting for approval`), and orange-tinted vertical guide bar.
5. **Uniform custom minimal SVG icon set (shared across iOS & macOS).**
   - Timeline rows use the cohesive 24×24 uniform-stroke (`2.1px`, round caps/joins) template SVG assets in `BYOKchat/Resources/Assets.xcassets`: `timeline.reasoning`, `timeline.tool`, `timeline.search`, `timeline.approval`, `timeline.warning`, `timeline.chevron.right`, `timeline.copy`, `timeline.expand`, and `timeline.activity`.
   - Always render them as `.template` vector images at explicit frame sizes (`13–14pt` leading icons, `11.5–12pt` warning, `10.5–11pt` chevron, `12–13pt` expand/copy) so iOS and macOS share identical crisp visual weight without SF Symbol scale mismatches.
6. **Synchronized expand/collapse on iOS `List` rows.**
   - Wrap `isExpanded.toggle()` / `expanded.toggle()` in `withAnimation(.snappy(duration: 0.2))` inside the `List`-backed iOS chat timeline (and do not add a separate `.animation(...)` on the chevron). Without `withAnimation`, SwiftUI snaps the expanded height immediately while `UICollectionView` animates the cell frame resize, making the entire header line jump upward and drop down by `ΔH / 2`.

---

## Key Implementation Files

- **iOS:**
  - `BYOKchat/Features/Chats/ChatComponents.swift` (`ChatAssistantActivityTimeline`, `ChatAssistantActivityTimelineView`, `ChatWebSearchActivityRow`, `ChatInlineReasoningDisclosure`)
  - `BYOKchat/Features/Chats/ChatView+Content.swift` (`MCPToolRunningCard`, `MCPToolResultRow`)
- **macOS:**
  - `BYOKmac/App/MacRichMessageView.swift` (`MacAssistantActivityTimeline`, `MacAssistantActivityTimelineView`, `MacWebSearchActivityRow`, `MacReasoningDisclosure`)
  - `BYOKmac/App/MacMCPViews.swift` (`MacMCPToolRunningCard`, `MacToolResultCard`)
- **Tests:**
  - `Tests/BYOKchatAppTests/AnswerContentParserTests.swift`
  - `Tests/BYOKmacTests/MacMCPModelTests.swift`
