# Proposal: Bottom Card Stack for Chat

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* `ChatCardStack` UI component for iOS (`BYOKchat`) and macOS (`BYOKmac`). None of the cards, flows, or components described here exist today or are guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

- **Status** — **Proposal only** (not implemented)
- **Platforms** — iOS and macOS
- **Proposed component** — `ChatCardStack`

Show one actionable card below the last message. When more cards are available, reveal up to two edges behind it, like a stack of iOS Lock Screen notifications. A count opens the full list. When nothing needs attention, leave the space empty.

The sketches use iOS dimensions. Labels, model names, costs and file sizes are illustrative. The [macOS adaptation](#macos-adaptation) uses the same priorities and lifecycle.

## Current banner and proposed stack

The existing `ChatBottomBannerView` and `MacBottomBannerView` already display one prioritized notice at a time with actions, dismissal and a pager. Keep the transcript placement and replace the pager with a visible stack.

### Current

```text
Assistant

Here's how you can implement this
using SwiftUI...

───────────────────────────────────────

Context trimmed            1/3  ‹ ›  ×
12 earlier messages were omitted
to fit the context window.

[ View usage ]

╭─────────────────────────────────────╮
│ Message...                          │
│ +                            Mic  ↑ │
╰─────────────────────────────────────╯
```

### Proposed

```text
Assistant

Here's how you can implement this
using SwiftUI...

╭─────────────────────────────────────╮
│ ⚠  Context trimmed           [3]  × │
│                                     │
│ 12 earlier messages were omitted    │
│ from the latest request.            │
│                                     │
│ [ View usage ]    New chat          │
╰─────────────────────────────────────╯
  ╰─────────────────────────────────╯
    ╰─────────────────────────────╯

╭─────────────────────────────────────╮
│ Message...                          │
│ +                            Mic  ↑ │
╰─────────────────────────────────────╯
```

Show the count only when there are multiple eligible cards. Include the front card in the count. Draw one rear edge for two cards and two rear edges for three or more. Keep the rear layers decorative so they never expose clipped text or duplicate accessibility elements.

## Card sizes

Use the smallest layout that lets someone understand the situation and take the next step. Heights are starting points. Let content grow for larger text and longer translations.

### Compact · 48–56 pt

```text
╭─────────────────────────────────────╮
│ ⚠  Context trimmed      [Usage]   × │
╰─────────────────────────────────────╯
```

Use for minor warnings, status and shortcuts with one obvious action.

### Standard · 96–132 pt

```text
╭─────────────────────────────────────╮
│ ⚿  API key required               × │
│                                     │
│ Add an API key to use GPT-5.        │
│                                     │
│ [ Add API key ]   Switch model      │
╰─────────────────────────────────────╯
```

Use for errors, warnings, recommendations and contextual offers. Put the most useful action first.

### Rich · 148–220 pt

```text
╭─────────────────────────────────────╮
│ ◇  Suggested skills               × │
│                                     │
│    Rewrite professionally         › │
│    Summarize this conversation    › │
│    Translate to Vietnamese        › │
│                                     │
│ Browse all skills                 › │
╰─────────────────────────────────────╯
```

Use for choices, progress, file previews and short workflows. Open a sheet when the task needs more room.

## Expanding and navigating the stack

Tap the count or the exposed edges to expand up to four cards in place. For more than four, open the full list in a bottom sheet.

```text
3 cards               Collapse   Clear

╭─────────────────────────────────────╮
│ ⚠  Context trimmed                × │
│ 12 messages were omitted.           │
│                                     │
│ [ View usage ]                      │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◇  Suggested skill                × │
│ Summarize this conversation.        │
│                                     │
│ [ Summarize ]                       │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ▤  Export ready                   × │
│ Conversation.pdf · 1.2 MB           │
│                                     │
│ [ Open ]    Share                   │
╰─────────────────────────────────────╯
```

| Interaction | Behavior |
| --- | --- |
| Tap the count or stacked edges | Show all eligible cards |
| Tap the body | Open details when available |
| Tap an action | Perform the labeled action |
| Swipe left or tap × | Dismiss the current card if allowed |
| Swipe right | Browse the next card without dismissing the current one |
| Long press | Offer applicable options such as Don't suggest again |
| Collapse | Return to one front card |
| Clear | Dismiss only cards that allow dismissal |
| Resolve the underlying issue | Remove the corresponding card automatically |

Keep the selected card stable while the user reads it. Never rotate cards on a timer. Provide visible controls and accessibility actions for gesture-based interactions. Label the count with its purpose, for example “Show all 3 cards.”

## Use cases

### Errors and recovery

Explain what happened and offer a way to continue. Use a red icon on a neutral background. Put technical details such as HTTP status, provider response and request ID behind a disclosure.

```text
╭─────────────────────────────────────╮
│ ⊗  Request failed                 × │
│                                     │
│ The provider didn't respond         │
│ within 60 seconds.                  │
│                                     │
│ [ Retry ]   Switch model        ... │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ⚿  API key required               × │
│                                     │
│ OpenAI needs an API key before      │
│ you can continue chatting.          │
│                                     │
│ [ Add API key ]   Switch model      │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◷  Rate limit reached             × │
│                                     │
│ You can retry in 42 seconds.        │
│                                     │
│ [ Retry in 42s ]   Switch model     │
╰─────────────────────────────────────╯
```

Show a countdown only when the provider supplies reliable retry timing. Enable **Retry** when the wait ends. Let the user decide whether to resend.

### Warnings

Use amber accents. Distinguish what already happened to the last request from what may happen on the next send.

```text
╭─────────────────────────────────────╮
│ ⚠  Context trimmed                × │
│                                     │
│ 12 earlier messages were omitted    │
│ from this request.                  │
│                                     │
│ [ View usage ]   Start new chat     │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◔  Context almost full            × │
│                                     │
│ █████████████████░░░   87%          │
│ 111K of 128K tokens                 │
│                                     │
│ [ Summarize ]    New chat           │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ $  Higher estimated cost          × │
│                                     │
│ This request may cost $0.42         │
│ because of attached documents.      │
│                                     │
│ [ Review ]    Switch model          │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ⚠  Images aren't supported        × │
│                                     │
│ The selected model can't read       │
│ your attached image.                │
│                                     │
│ [ Switch model ]   Remove image     │
╰─────────────────────────────────────╯
```

Use the selected model's capabilities and available pricing data. Label estimates clearly. The [live context meter proposal](live-context-meter-proposal.md) covers token budgeting and thresholds.

### Onboarding and provider connection

Use each card to guide one setup step. Retire it once the user completes that step.

```text
╭─────────────────────────────────────╮
│ ◇  Free preview ended             × │
│                                     │
│ Continue this conversation with     │
│ your own provider API key.          │
│                                     │
│ [ Connect provider ]   Learn more   │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ✓  OpenAI connected               × │
│                                     │
│ 24 models available. Choose a       │
│ model to start chatting.            │
│                                     │
│ [ Choose model ]                    │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ⌂  Try a local model              × │
│                                     │
│ Chat privately with a model         │
│ running on your own computer.       │
│                                     │
│ [ Set up Ollama ]   Learn more      │
╰─────────────────────────────────────╯
```

### Pro upsells

Show an offer when the user tries to use a related feature. Use a small Pro badge and the app accent. Preserve a useful path for users who want to continue on their current plan.

```text
╭─────────────────────────────────────╮
│ ✦  Search everything       PRO    × │
│                                     │
│ Find text inside messages and       │
│ attachments across your chats.      │
│                                     │
│ [ Explore Pro ]   Maybe later       │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ✦  Add more providers      PRO    × │
│                                     │
│ Keep multiple connections and       │
│ switch between them anytime.        │
│                                     │
│ [ Upgrade to Pro ]   Manage         │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ✦  Unlock more connections     ›  × │
╰─────────────────────────────────────╯
```

Show at most one upsell. Suppress offers during error recovery and for users who already have the feature. Respect dismissal across sessions. A new assistant response alone should never trigger an offer.

### Optional sponsored content

Prefer contextual Pro offers and provider discovery. If the product introduces third-party ads, reserve them for times when no useful card is eligible.

```text
╭─────────────────────────────────────╮
│ Sponsored                         × │
│                                     │
│ ┌─────┐  Example AI                 │
│ │Logo │  Access multiple models     │
│ └─────┘  through one API key.       │
│                                     │
│ [ Learn more ↗ ]                ... │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ AD  Example AI · Explore API ↗    × │
╰─────────────────────────────────────╯
```

- Always display **Sponsored** or **Ad** and identify external links.
- Keep ads visually distinct from system warnings and assistant messages.
- Never use conversation contents or API keys for ad targeting.
- Keep sponsored content out of model requests.
- Suppress ads during errors, active tasks and command selection.
- Provide controls to dismiss, hide or report an ad.

### Skills

Use the current task to choose relevant suggestions. A PDF attachment, code response and long conversation might produce the following cards respectively.

```text
╭─────────────────────────────────────╮
│ ◇  Work with this PDF             × │
│                                     │
│    Summarize document             › │
│    Extract action items           › │
│    Generate questions             › │
│                                     │
│ All skills                        › │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◇  Continue with a skill          × │
│                                     │
│ [ Review code ] [ Write tests ]     │
│ [ Explain ]     [ Optimize ]        │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◇  Save conversation context      × │
│                                     │
│ Create a summary you can carry      │
│ into a new conversation.            │
│                                     │
│ [ Create summary ]                  │
╰─────────────────────────────────────╯
```

Keep the same card identity as a skill moves through configuration, execution and completion. Show measurable progress when available and an indeterminate indicator otherwise.

```text
╭─────────────────────────────────────╮
│ ◇  Translate                      × │
│                                     │
│ From    Auto detect               › │
│ To      Vietnamese                › │
│ Tone    Natural                   › │
│                                     │
│ [ Apply to draft ]                  │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◌  Analyzing document               │
│                                     │
│ ████████████░░░░░░░░   60%          │
│ Processing page 12 of 20            │
│                                     │
│ [ Cancel ]                          │
╰─────────────────────────────────────╯

Suggested → Configure → Send → Running → Completed → Open output
                                  │
                                  └── Failed → Retry
```

### Slash commands

Temporarily use the card area for a command palette. Keep commands outside the notice queue. On iOS, anchor the palette above the input while the keyboard is visible. Restore the previous stack when selection finishes or the user cancels.

```text
╭─────────────────────────────────────╮
│ /  Commands                       × │
│                                     │
│ ◇  /summarize     Summarize chat    │
│ ◇  /translate     Translate text    │
│ ▤  /export        Export chat       │
│ ⌘  /model         Switch model      │
│ +  /new           New chat          │
│                                     │
│ Browse all commands               › │
╰─────────────────────────────────────╯
╭─────────────────────────────────────╮
│ /|                                  │
╰─────────────────────────────────────╯
```

Filter locally as the user types. Here the vertical bar marks the insertion point.

```text
╭─────────────────────────────────────╮
│ ◇  /summarize                     ↵ │
│    Summarize this conversation      │
│                                     │
│ ▤  /summary-file                    │
│    Save summary as a document        │
╰─────────────────────────────────────╯
╭─────────────────────────────────────╮
│ /sum|                               │
╰─────────────────────────────────────╯
```

A skill with options could use the same space for a short configuration step.

```text
╭─────────────────────────────────────╮
│ ◇  Summarize                      × │
│                                     │
│ Length                              │
│ [ Short ]   Medium   Detailed       │
│                                     │
│ Format                              │
│ [ Bullets ]   Paragraph             │
│                                     │
│ [ Apply to draft ]                  │
╰─────────────────────────────────────╯
```

Follow the [skills and slash commands proposal](skills-and-slash-commands-proposal.md). Selecting a skill attaches it to the draft, preserves text and attachments, and waits for an explicit send. Selecting an app action opens its local flow. Typing or pasting a command alone never runs it.

### Output and artifacts

Keep the full response in the conversation. Use the card for quick access to the result. Dismissing it must preserve the underlying artifact.

```text
╭─────────────────────────────────────╮
│ ✓  File ready                     × │
│                                     │
│ ┌─────┐  Marketing-plan.pdf         │
│ │ PDF │  12 pages · 1.4 MB          │
│ └─────┘                             │
│                                     │
│ [ Open ]   Save   Share             │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ✓  4 images generated             × │
│                                     │
│ ┌─────┐ ┌─────┐ ┌─────┐ ┌─────┐     │
│ │     │ │     │ │     │ │     │     │
│ └─────┘ └─────┘ └─────┘ └─────┘     │
│                                     │
│ [ View all ]   Save to Library      │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ </>  Code generated               × │
│                                     │
│ ContentView.swift                   │
│ Swift · 142 lines                   │
│                                     │
│ [ Preview ]   Copy   Save           │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ▤  3 files ready                  × │
│                                     │
│ PDF   Report.pdf             1.2 MB │
│ CSV   Results.csv             42 KB │
│ MD    Summary.md               8 KB │
│                                     │
│ [ Save all ]   Share                │
╰─────────────────────────────────────╯
```

Group related outputs from a single operation. For a large batch, show a few previews, the total count and a **View all** action.

### Tool calls and MCP

BYOKchat already has separate MCP approval and elicitation cards. Share the visual language while preserving their decision flows. Keep detailed tool history in the [reasoning and tool-call timeline](../reasoning-timeline-design.md).

```text
╭─────────────────────────────────────╮
│ ⚿  Permission required              │
│                                     │
│ GitHub wants to create an issue     │
│ in hoangbkit/BYOKchat.              │
│                                     │
│ View arguments                    › │
│                                     │
│ [ Allow once ]   Deny               │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ◌  Working with GitHub              │
│                                     │
│ ✓  Read repository                  │
│ ✓  Find related issues              │
│ ◌  Create issue                     │
│                                     │
│ [ Stop ]                            │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ ?  Choose a destination             │
│                                     │
│ Where should I save the report?     │
│                                     │
│ (•) Library                         │
│ ( ) Files                           │
│ ( ) iCloud Drive                    │
│                                     │
│ [ Continue ]   Cancel               │
╰─────────────────────────────────────╯
```

Keep pending approvals discoverable until an explicit decision or expiry. Omit the dismiss button. Swiping, clearing the stack or closing the palette must never grant permission.

### Follow-up suggestions

Offer relevant next steps after a completed response. Avoid repeating generic suggestions after every turn. Make any additional model requests for suggestions opt-in because users pay for their own tokens.

```text
╭─────────────────────────────────────╮
│ ✦  Continue exploring             × │
│                                     │
│ [ Explain more simply ]             │
│ [ Give me an example ]              │
│ [ Compare alternatives ]            │
╰─────────────────────────────────────╯

╭─────────────────────────────────────╮
│ [ Explain ] [ Example ] [ More ]    │
╰─────────────────────────────────────╯
```

### Other possibilities

| Use case | Card content | Primary action |
| --- | --- | --- |
| Model unavailable | Selected model was removed | Switch model |
| Offline | Waiting for network connection | Retry |
| Interrupted generation | Response stopped unexpectedly | Continue |
| Pending messages | 3 messages waiting | Review queue |
| Failed attachment | Couldn't process document | Retry |
| Large attachment | Estimated 48K tokens | Review |
| Memory | Suggested preference to remember | Save memory |
| Translation | Detected another language | Translate |
| Branching | Continue from an earlier message | Create branch |
| Usage | Latest response cost and tokens | View usage |
| Project | Move this conversation into a project | Choose project |
| Clipboard | Pasted content is unusually large | Attach as file |
| Scheduled task | Task completed in background | View result |
| Model comparison | Responses from 3 models ready | Compare |
| Undo | Conversation moved to project | Undo |

## Priority and eligibility

First decide which cards belong in the current conversation. Remove resolved, expired, dismissed and duplicate items. Suppress irrelevant suggestions and promotions. Then order the remaining cards by priority.

| Priority | Category | Example |
| --- | --- | --- |
| P0 | Required interaction | MCP approval, requested input |
| P1 | Blocking error | Invalid API key, provider unavailable |
| P2 | Active task | Exporting, processing a document |
| P3 | Warning | Context trimmed, high cost |
| P4 | Output | Generated file, completed task |
| P5 | Contextual assistance | Skills, follow-up suggestions |
| P6 | Education | Feature discovery, onboarding |
| P7 | Upsell | Relevant Pro feature |
| P8 | Advertising | Sponsored provider |

Slash commands and explicit skill configuration temporarily use the presentation area outside this queue. Preserve pending decisions and restore the selected notice when it is still eligible.

### Example with five candidates

An API key fails, the last request omitted context, a PDF is ready, a skill matches the conversation and a Pro offer is available. Suppress the skill suggestion and upsell during recovery. Count only the three remaining cards.

```text
╭─────────────────────────────────────╮
│ ⊗  Invalid API key           [3]  × │
│                                     │
│ Your provider rejected this key.    │
│                                     │
│ [ Update key ]   Switch model       │
╰─────────────────────────────────────╯
  ╰─────────────────────────────────╯   Context trimmed
    ╰─────────────────────────────╯     PDF ready
```

After the key is fixed, remove its card automatically. The warning comes forward and the PDF stays accessible.

```text
╭─────────────────────────────────────╮
│ ⚠  Context trimmed           [2]  × │
│                                     │
│ 12 earlier messages were omitted.   │
│                                     │
│ [ View usage ]                      │
╰─────────────────────────────────────╯
  ╰─────────────────────────────────╯   PDF ready
```

## Lifecycle and dismissal

| Card | When it disappears or changes |
| --- | --- |
| Invalid API key | Credential fixed or dismissed until the next relevant failure |
| Rate limit | Restriction expires or request succeeds |
| Context trimmed | Next applicable request or dismissal |
| Running task | Changes to completion or failure, or ends on cancellation |
| Output | Opened, dismissed or superseded |
| Skill suggestion | Conversation context changes |
| Slash commands | Command selected or cancelled |
| Upsell | Dismissed, purchased or no longer relevant |
| Ad | Dismissed or session ends |
| Approval | Explicit decision or request expiry |

Offer dismissal choices only where they make sense.

- **Dismiss** hides the current occurrence.
- **Remind me later** hides it for a defined period.
- **Don't show again** disables a category or suggestion.

Extend the existing `dismissedBottomBannerIDs` behavior with scopes for conversations, tasks, accounts and user preferences. A dismissed warning in one chat should never silently hide a new failure in another.

## Visual specifications

Use a neutral elevated surface and reserve color for icons, small indicators and relevant actions. Pair icons with text so meaning survives without color.

```text
        14 pt padding
         │
         ▼
╭─────────────────────────────────────╮
│ ◇  Card title                [3]  × │
│                                     │
│    Supporting description           │
│    usually fits in two lines.       │
│                                     │
│    [ Primary ]   Secondary          │
╰─────────────────────────────────────╯
  ╰─────────────────────────────────╯   5 pt
    ╰─────────────────────────────╯     5 pt
```

| Property | Recommendation |
| --- | --- |
| Corner radius | 18–20 pt |
| Horizontal margin | 12–16 pt |
| Internal padding | 12–14 pt |
| Title | 15 pt semibold |
| Description | 14 pt regular |
| Icon | 18–20 pt |
| Button | 13–14 pt semibold |
| Border | Subtle 0.5 pt stroke |
| Background | Theme's elevated surface |
| Shadow | Very subtle |
| Rear card inset | 8 pt per layer |
| Rear card exposure | 5–6 pt per layer |
| Maximum visible layers | 3 |
| Interactive hit targets | At least 44 × 44 pt on iOS |

### Semantic colors and symbols

| Type | Icon or label | Accent |
| --- | --- | --- |
| Error | `exclamationmark.circle.fill` | Red |
| Warning | `exclamationmark.triangle.fill` | Orange |
| Information | `info.circle.fill` | Blue |
| Success | `checkmark.circle.fill` | Green |
| Skill | `sparkles` | Purple |
| Output | `doc.fill` | App accent |
| Running | Progress indicator | App accent |
| Pro | `crown.fill` | App accent |
| Advertisement | Sponsored label | Secondary |

### Dismissal animation

```text
Before dismissal       After dismissal

╭──────────────╮
│      A       │ ────►
╰──────────────╯        ╭──────────────╮
  ╰──── B ───╯    ───►  │      B       │
    ╰── C ─╯            ╰──────────────╯
                          ╰──── C ───╯
```

Slide the front card away, bring the second to full width and move the third forward. Adjust the stack height over roughly 200–280 ms. Use a simple fade with Reduce Motion enabled.

## Choosing the right UI

Give a card space when it helps someone make a decision, recover from a problem or continue a task.

| Component | Responsibility | Example |
| --- | --- | --- |
| Toast | Short-lived confirmation | Copied, Saved to Photos |
| Bottom card | Actionable contextual information | Invalid API key, 3 files ready |
| Chat message | Conversation history | AI-generated explanation |
| Sheet | Detailed configuration or complex workflow | Configure provider |
| Alert | Critical confirmation | Delete all conversations |
| Inline attachment | Content belonging to a message | Uploaded document |

## Implementation outline

### Existing code

| Source | Responsibility |
| --- | --- |
| [ChatComponents.swift](../../BYOKchat/Features/Chats/ChatComponents.swift) | iOS `ChatConversationBanner` and `ChatBottomBannerView` |
| [ChatView+Content.swift](../../BYOKchat/Features/Chats/ChatView+Content.swift) | iOS banner eligibility, ordering and actions |
| [ExperimentalNativeTranscriptView.swift](../../BYOKchat/Features/Chats/ExperimentalNativeTranscriptView.swift) | iOS transcript integration |
| [MacChatPaneView.swift](../../BYOKmac/App/MacChatPaneView.swift) | macOS banner model, builder and presentation |
| [MacExperimentalNativeRenderer.swift](../../BYOKmac/App/MacExperimentalNativeRenderer.swift) | macOS transcript integration |

### Proposed structure

```text
Errors   Warnings   Skills   Outputs   Offers
   │         │         │        │        │
   └─────────┴─────────┼────────┴────────┘
                       ▼
              ChatCardCoordinator
              ┌─────────────────┐
              │ Eligibility     │
              │ Deduplication   │
              │ Priority        │
              │ Dismissal       │
              │ Expiration      │
              └────────┬────────┘
                       ▼
                 ChatCardStack
                       │
           ┌───────────┼───────────┐
           ▼           ▼           ▼
        Compact     Standard      Rich
```

Separate the card's purpose from its content layout. A warning can use a short notice or a progress meter. A skill can start as a suggestion and become an output preview. The following Swift sketch leaves payloads and policies open for implementation.

```swift
struct ChatCard: Identifiable {
    let id: String
    let kind: Kind
    let priority: Priority
    let content: Content
    let actions: [Action]
    let dismissal: DismissalPolicy
    let lifetime: Lifetime

    enum Kind {
        case error, warning, information, success
        case progress, approval, skill, output
        case onboarding, upsell, sponsored
    }

    enum Content {
        case notice(NoticeContent)
        case progress(ProgressContent)
        case suggestions(SuggestionContent)
        case files(FileContent)
        case images(ImageContent)
        case skill(SkillContent)
        case approval(ApprovalContent)
    }
}
```

### Visibility during generation

The current iOS `conversationBottomBanners` function returns an empty list while generating. As the stack gains new content, evaluate visibility per category.

| Category | During generation |
| --- | --- |
| Required approval | Show |
| Active tool progress | Show |
| Relevant blocking error | Show |
| Background task completion | Optional |
| Context warning | Usually defer until completion |
| Skill suggestion | Hide |
| Upsell | Hide |
| Ad | Hide |

## macOS adaptation

Keep the same ordering and lifecycle. Match the conversation width and use horizontal layouts when space permits.

```text
╭──────────────────────────────────────────────────────────────╮
│ ⚠  Context trimmed                            [3]  ‹  ›  ×   │
│    12 earlier messages were omitted.                         │
│                                                              │
│    [ View usage ]   Start new chat                           │
╰──────────────────────────────────────────────────────────────╯
   ╰────────────────────────────────────────────────────────╯
      ╰──────────────────────────────────────────────────╯

╭──────────────────────────────────────────────────────────────╮
│ ⚠  Context trimmed · 12 messages omitted    [View usage]   ×  │
╰──────────────────────────────────────────────────────────────╯
```

- Reveal previous and next controls on hover or keyboard focus.
- Support keyboard navigation and Escape to collapse or close the active presentation.
- Show slash commands in a popover near the editor. Return selects a command without sending the draft.
- Expose additional options through a context menu.
- Support dragging generated files into Finder.

## Recommended rollout

| Phase | Scope |
| --- | --- |
| 1. Foundation | Migrate existing banners, add stacked edges, count, expansion and dismissal |
| 2. Recovery | Request errors, model compatibility, context and cost warnings |
| 3. Productivity | Generated files, image previews, task progress and MCP visual consistency |
| 4. Skills and commands | Skill selection, slash commands and contextual suggestions |
| 5. Monetization | Contextual Pro upsells and optional sponsored cards |

Keep three modes under one visual design. **Passive** cards explain issues and offers. **Interactive** cards collect choices or configure skills. **Activity** cards track work and expose outputs. An ordinary conversation can pass through every turn with the stack empty.
