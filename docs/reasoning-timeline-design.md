# Reasoning & Tool-Call Timeline Design (iOS & macOS)

> **Status:** Implemented across **iOS (`BYOKchat`)** and **macOS (`BYOKmac`)** inside [Packages/BYOKChatRenderer](../Packages/BYOKChatRenderer/).
> **Related:** [Chat Renderer](./chat-renderer.md)

The timeline uses one custom sparkle (`timeline.activity`) for the activity summary and small circular nodes for individual steps. The goal is to keep long runs easy to scan while keeping the assistant's answer visually dominant.

---

## Design Decisions

| Decision | Selected behavior | Trade-off to review |
| --- | --- | --- |
| Which rows get the sparkle? | All summary and standalone activity headers, except approval waits, which keep the shield (`timeline.approval`). | A consistent header loses instant distinction between tools, searches, and reasoning. |
| How much motion? | Rotate the sparkle while working. Gently pulse only the active node centers when expanded. | Several parallel calls could be distracting. Compare with a rotating header and static active nodes. |
| Where does the line end? | At the last node when collapsed; extends down beside the last step's expanded content when open (and beside expanded standalone disclosures). | Keeps the last open detail visually anchored to the timeline with one single rail and no double vertical lines. |
| What happens on failure? | Tint the failed node, warning, and `ERROR` text orange. Keep the connecting line neutral and retain the summary failure count. | Localizes failures cleanly on the single rail without tinting the outer line. |

---

## Appearance

The symbols below stand in for the actual `timeline.activity` SVG and Core Graphics circles. Blank spaces illustrate alignment, not extra rows. A standalone step keeps one direct disclosure without a wrapper or connecting line. A multi-step message starts collapsed.

### Collapsed

```text
✧ Thought for 24s · 3 tool calls (1 failed) ›
```

### Expanded with open details and failure

```text
✧ Thought for 24s · 3 tool calls (1 failed) ⌄
│
○  Check branch permissions before attempting… ›
│
●  The shard writes are atomic, so we only need
│  to verify the fallback persistence path when
│  the primary store is locked.
│
●  GitHub · Search Code · atomic ⌄  [expand]
│  Check atomic shard writes in the storage layer first.
│  ARGUMENTS
│  { "query" : "atomic" }
│  RESULT
│  { "matches" : 3 }
│
⊙  GitHub · Update File · main  ⚠ Failed ⌄  [expand]
│  ARGUMENTS
│  { "branch" : "main" }
│  ERROR
│  { "message" : "Branch is protected" }
│
○  GitHub · Create Branch · fix/auth ›
│
●  First, compare the file lock lifecycle across
│  iOS background transitions and macOS window
│  closes…
│  … 14 more lines · Open full view
```

### Live activity with parallel calls

```text
✧ Running 2 tools… ⌄
│
○  Thought ›
│
◉  GitHub · Read File · Running… ›
│
◉  GitHub · Search Code · Running… ›
```

Use a single top-level line for live reasoning, tool calls, approval waits, and web searches. During an approval wait the static `timeline.approval` shield replaces the sparkle. Other calls can continue running independently.

### Folded long run (more than 10 steps)

```text
✧ Thought for 42s · 14 tool calls (1 failed) ⌄
│
⋮  Show 4 earlier steps
│
⊙  GitHub · Update File · ChatRuntime.swift  ⚠ Failed ›
│
⋮  Show 5 hidden steps
│
○  GitHub · Create Branch · fix/auth ›
│
○  GitHub · Open PR · #42 ›
│
○  Thought ›
```

When an expanded multi-step run exceeds 10 steps, contiguous earlier completed runs of 2+ steps fold into inline toggle rows (`⋮ Show N earlier/hidden steps`) on the 1 pt rail. Failed steps, approval waits, active/running steps, user-expanded steps, the last 4 steps, and the final node stay pinned visible. Tapping any fold row reveals the full chronological trace; collapsing the summary wrapper resets folding.

### Standalone reasoning

```text
✧ Thinking… ›
✧ Thought for 6s ›
✧ Thought for 6s ⌄
│  Inspect ConversationShardPersistence before
│  summarizing storage guarantees.
```

The standalone lines show successive states of one disclosure (no rail when collapsed; single 1 pt rail centered under `✧` when expanded).

---

## Visual Targets

| Element | Target values |
| --- | --- |
| Header | Existing 14 pt template [activity SVG](../BYOKchat/Resources/Assets.xcassets/timeline.activity.imageset/timeline.activity.svg), centered in a fixed slot |
| Connecting line | 1 pt, low contrast, centered under the sparkle, interrupted around hollow nodes |
| Completed step | 6 pt hollow circle, 1.25 pt stroke, muted foreground |
| Expanded step | 6 pt filled circle, secondary foreground |
| Running step | 8 pt ring with a visible center, 1.6 s pulse |
| Failure or approval | Orange ring and center with explicit inline status, retained even when expanded |
| Child label | Regular when collapsed, emphasized when expanded, about 10 pt after the node edge |
| Child header height | 32 pt minimum on iOS and 26 pt minimum on macOS (check hit regions separately) |
| Detail | Flush-left under the step title (`titleOrigin.x`), anchored by the single 1 pt rail (no inner 2 pt bar) |

Failure and approval styling takes priority over running, then expanded, then completed. Motion and color are supplementary. Preserve status text, adjacent chevrons, copy and expand actions, and the one-line rule for collapsed steps.

---

## Core Design Invariants

1. **Trailing chevron (`›` / `⌄`) sits right next to the title/status text.**
   - Never add `Spacer()` or `.frame(maxWidth: .infinity)` to push the chevron to the far right edge.
2. **Strictly one compact line per collapsed sub-item.**
   - Embedded completed reasoning steps use their cleaned 1-line excerpt directly as the row title (no redundant `Thought` label). Short 1-line thoughts render non-expandable with no chevron; multi-line thoughts show a trailing `›` and expand in place beside `●` (clipping above 10 lines / 600 chars with a tappable `Open full view` link; no `[copy]` or header `[expand]` buttons).
   - No argument preview lines (second line or inline chips) on collapsed tool call rows. Tool calls append a single concise muted target hint extracted from common JSON argument keys (`path`, `url`, `query`, `command`, etc.) on the same line, tail-truncated cleanly before inline status and chevron.
   - No loose multi-line intermediate narration paragraphs sitting between tool call rows; attach round notes (`round.assistantText`) to the round's first tool call and show them inside its expanded details above `ARGUMENTS` (only emit standalone narration if a round has no tool calls).
3. **One connecting 1 pt rail and one node per activity step.**
   - Center the neutral 1 pt line under the header icon. Leave clear gaps around nodes and fold markers. Stop at the last node when collapsed, and extend down beside the last step's expanded content when open (and beside expanded standalone disclosures). Narration has no node. Omit the line when there are no nodes.
   - Draw a 6 pt hollow circle with a 1.25 pt stroke for completed steps. Fill it with `textSecondaryRGBA` when expanded. Running steps have an 8 pt ring and a visible center. Step text stays aligned. Minimum child header heights are 32 pt on iOS and 26 pt on macOS.
   - Align all expanded step details flush-left under the step title (`titleOrigin.x`) with no secondary inner vertical bar.
   - In expanded reasoning prose, collapse blank and whitespace-only lines to a single paragraph break. Keep the 4.5 pt line spacing and 8 pt paragraph spacing. Preserve blank lines within fenced and indented code, and keep the original text for storage and full-screen expansion.
4. **Use plain inline status text for failures and approvals.**
   - Orange ring and center, warning or approval text, and orange `ERROR` section take priority over normal running or expanded appearance. Keep the connecting line neutral. Preserve the summary failure count `(N failed)` and avoid badges.
5. **Share template SVGs and motion rules on iOS and macOS.**
   - Use the 14 pt `timeline.activity` sparkle for the initial streaming placeholder, standalone disclosures, and summary headers. Use the 14 pt `timeline.approval` shield while waiting. Draw child nodes directly in Core Graphics. Keep the custom 12 pt warning, 11 pt chevron, and 13 pt copy and expand assets.
   - Rotate the sparkle clockwise once every 4 seconds at constant speed while working. Leave it stationary on completion. Pulse running node centers every 1.6 seconds. Preserve animation phase during updates (`isRemovedOnCompletion = false`) and remove moving layers on reuse or detachment.
   - Reduce Motion disables both effects immediately. Keep a visible center on running nodes, explicit status text, and accessible disclosures. Decorative layers add no accessibility stops.
6. **Inline JSON payload formatting & truncation.**
   - Pretty-print valid JSON tool arguments/results inline with muted syntax highlighting on a transparent background (preserving orange `ERROR` styling), cap inline previews at 24 lines / 1,600 chars with a tappable `Open full view` action, and keep full unclipped content in `[expand]`.

---

## Implementation Paths

Both apps supply timeline payloads through [ExperimentalNativeTranscriptView.swift](../BYOKchat/Features/Chats/ExperimentalNativeTranscriptView.swift) (iOS) and [MacExperimentalNativeRenderer.swift](../BYOKmac/App/MacExperimentalNativeRenderer.swift) (macOS). The native renderer lives in [Packages/BYOKChatRenderer](../Packages/BYOKChatRenderer/).

- **Model & geometry:** `Sources/BYOKChatRendererCore/Model/TranscriptInputMessage.swift`, `Layout/CoreTextLayouter.swift`, `Layout/BlockLayoutSnapshot.swift`, `Layout/TranscriptLayoutEngine.swift`
- **Drawing & motion:** `Sources/BYOKChatRendererCore/Rendering/CoreTextBlockDrawer.swift`, `Rendering/TimelineMotion.swift`
- **Platform cells:** `Sources/BYOKChatRendererUIKit/Cells/TranscriptBlockCells.swift` (iOS), `Sources/BYOKChatRendererAppKit/Cells/MacTranscriptBlockCellViews.swift` (macOS)
- **Tests:** `Tests/BYOKChatRendererCoreTests/Slice1BTimelineAndCitationsTests.swift`

---

## Visual Verification Checklist

| Scenario | What to look for |
| --- | --- |
| Narrow iPhone and resized Mac window | No clipped status, overlap, or accidental action taps |
| Light and dark themes | Hollow nodes remain hollow, lines are visible and subtle |
| 30+ steps with several open details | Continuous alignment, clear endpoint, no line through a node, and >10-step folding behavior |
| Thinking → tool → approval → running → answer | Stable slot, shield during approval, static sparkle at completion |
| Failure followed by a successful retry | Only the failed step carries the warning, summary retains the failure count |
| Scrolling, cell reuse, backgrounding, and reopening history | No stale pulse, frozen animation, rotating completed row, or duplicate sparkle |
| Reduce Motion and VoiceOver | State remains understandable without motion or color; decorative nodes add no focus stops |
