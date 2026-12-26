# Proposal: iOS Share Extension — Open a Prefilled Chat

> [!WARNING]
> **Unapproved Design Proposal — Not Implemented / Not Committed Roadmap.**
> This document explores a *proposed* iOS Share Extension for `BYOKchat`. No Share Extension target, App Group handoff, or share-sheet flow described here exists today or is guaranteed to ship.
> **For AI agents and contributors:** Do **not** treat anything in this file as current behavior, established fact, or a committed future feature set when making decisions elsewhere in this repository. Always verify against the actual source code.

**Status: Proposal only (not implemented)** · **iPhone · iOS 26+ · Native Share Extension proposed for prototyping · Release decision pending verification**

## Confirmed decisions

| Decision | Choice | Reason |
| --- | --- | --- |
| 1. Access | Free | Sharing is an everyday entry point. Preparing a message locally incurs no provider charges. |
| 2. Experience | Share → BYOK Chat → composer with the content ready to send | The user can ask a question immediately, choose a model and edit attachments in the familiar chat screen. No inbox, separate draft review or AI call in the share sheet. |
| 4. Supported content | Text, URLs and all file types accepted by the iOS chat composer, including multiple attachments | Sharing and attaching directly follow the same rules as file support evolves. |
| 5. Current chat | Append shared content to the current chat, including an unfinished message. | Preserve the conversation context, unsent text and existing attachments without a destination prompt. |
| 6. No active chat | Open a new standalone chat on cold launch or when sharing from a non-chat screen such as Settings or Library. | Keep the flow immediate and avoid adding content to an unrelated conversation. |
| 7. Shared URLs | Insert the URL as editable plain text. | The user can review or edit the link immediately without contacting the site. |
| 8. Individual file failures | Import valid files and report each skipped file and its reason. | One unreadable or oversized file should not force the user to select the others again. |

For example, type “Compare these screenshots” and attach one image. Share a second screenshot from Photos. BYOK Chat returns to the same conversation with the question and both images ready for review. Only the user initiates sending.

## Decision 3 — Prototype the native handoff first

**Recommendation.** Start with the native app icon because it offers the shortest path to the composer without requiring users to install a shortcut. Prove the app switch with one Safari URL before investing in file handling. Keep the Shortcut + App Intent option as a fallback if the native route proves unreliable or unsuitable for release.

[Expo’s sharing documentation](https://docs.expo.dev/versions/latest/sdk/sharing/) describes an experimental iOS implementation that opens the main app from a Share Extension. Expo warns that this could stop working in a future iOS release. [Apple Developer Technical Support](https://developer.apple.com/forums/thread/779644) confirms there is no supported API for that launch. This makes the behavior worth prototyping while leaving compatibility and App Review risks unresolved. The exact mechanisms used by DeepSeek and ChatGPT remain unverified.

| Question | A. Native Share Extension | B. Shortcut + App Intent |
| --- | --- | --- |
| Where does it appear? | BYOK Chat in the share sheet’s app row for supported content | **Ask BYOK Chat** in the actions list |
| What setup is required? | Bundled with the app. Users may need to find it under **More**. | Users add a shortcut once and enable **Show in Share Sheet**. |
| What opens the app? | The prototype attempts to open a custom URL through the UIKit responder chain. This workaround is unsupported. | A foreground App Intent requests that iOS open BYOK Chat before running the action. |
| Main trade-off | Familiar entry point with uncertainty around the app switch, OS compatibility and App Review | Documented launch mechanism with extra setup and less prominent placement |

### A. Native Share Extension

**Desired flow** — Share → BYOK Chat icon → app opens with the content ready to send.

1. **Configure the targets.** In [project.yml](../../project.yml), embed an iOS extension using `com.apple.share-services`, register the `byokchat` URL scheme on the main app, and enable the same [App Group](https://developer.apple.com/documentation/xcode/configuring-app-groups) on both targets. Keep credentials and provider calls in the main app.
2. **Receive the share.** Read the Safari URL with `NSItemProvider`. Save it in a versioned request with a random UUID and creation time. Publish the completed request atomically in the group container before attempting to open the app.
3. **Attempt the switch.** Isolate the unsupported responder-chain lookup and URL-opening call in one replaceable extension component. Open `byokchat://share/<uuid>` with only the request ID. The App Group carries the content. The URL identifies which request to claim.
4. **Claim the request once.** Handle the URL at the app root with `.onOpenURL`. Accept only the expected scheme, host and UUID matching a fresh, unclaimed request. Atomically claim it, then pass it to the app’s share coordinator. Ignore malformed, expired or repeated links. Never import unrelated staged items on ordinary launches.
5. **Handle failure.** If the launch attempt fails, explain that BYOK Chat could not open and offer Retry or Cancel. Retry the same request ID. On cancellation, remove unclaimed data. Expire abandoned requests after 15 minutes and clean them up on the next app or extension run. A successful URL-open callback alone cannot confirm delivery to the composer.
6. **Expand to files after the Safari handoff works.** Copy [temporary file representations](https://developer.apple.com/documentation/foundation/nsitemprovider/loadfilerepresentation%28fortypeidentifier%3Acompletionhandler%3A%29) before access expires, using generated filenames inside the request directory. Validate file paths and sizes in the app before reading them. Remove temporary files after import.

**Prototype success criteria.** On a physical iPhone, selecting the icon should foreground BYOK Chat from both a cold launch and a warm resume, insert the exact URL once, and leave the message unsent. Repeat for selected text, images and files. Verify each source separately because [document opening](https://developer.apple.com/documentation/uikit/synchronizing-documents-in-the-icloud-environment) can succeed for compatible files even when the extension handoff fails. Review the unsupported launch dependency before deciding whether to ship.

### B. Fallback — Shortcut + foreground App Intent

**Desired flow after setup** — Share → Ask BYOK Chat action → app opens with the content ready to send.

- Provide a ready-made [Share Sheet Shortcut](https://support.apple.com/guide/shortcuts/launch-a-shortcut-from-another-app-apd163eb9f95/ios) that passes Shortcut Input to an App Intent in the iOS app target.
- Use [immediate foreground mode](https://developer.apple.com/documentation/appintents/appintent/supportedmodes-5zhmb). Pass text and URLs as editable text and copy [IntentFile](https://developer.apple.com/documentation/appintents/intentfile/fileurl) content while access is valid. This path needs no separate extension target or App Group.

If this option is needed, record setup steps and permission prompts on first use and repeat use. Check whether Shortcuts preserves selected text, URLs, image order and PDF filenames. If input conversion loses information, use separate text and file actions behind one shortcut.

## Shared implementation for either option

### 1. Prepare the content locally

| Supported input | Composer result | Reason |
| --- | --- | --- |
| Selected text | Editable text with line breaks preserved | The user can add a question directly. |
| HTTP or HTTPS link | Insert the URL once as plain text. Preserve any distinct text the user shared alongside it. | Avoid duplicate input. Skip automatic page fetching, content extraction and remote preview requests. |
| Photos or screenshots | Removable image attachments in selection order | Reuse the normal image workflow. |
| Any file the composer accepts, including PDF, TXT, Markdown and CSV | Removable attachment for each file, in selection order | Preserve filenames and keep shared documents distinct from selected text. |

The [iOS file picker](../../BYOKchat/Features/Chats/ChatView.swift) accepts `.item` with multiple selection. Apply the same import checks to shared files, including rejecting folders and empty files. Avoid a separate list of allowed extensions. A file the composer accepts may still be incompatible with the selected provider or model.

Create a request with a unique ID, optional text and ordered attachments. Use app-private temporary files for large inputs and clean up after transfer, cancellation or failure. Never put payloads in deep links or analytics.

Reuse [LibraryImportSupport](../../BYOKchat/Features/Library/LibraryView.swift) to prepare each item independently. Skip folders, empty or unreadable files, failed image conversions and files over 20 MiB. Keep valid files in selection order and preserve any shared text. Show one error summary identifying each skipped item by filename or selection position and explaining why it failed. If nothing can be imported, leave the composer unchanged and release temporary copies.

**Apply the same partial import rule to combined limits.** Count existing attachments first. Check each incoming file in selection order against the remaining [composer capacity](../../BYOKchat/Features/Chats/ChatInputComposer.swift) of 8 attachments and 40 MiB total. Add each file that fits. If one is too large for the remaining space, skip it and continue checking smaller files. Include skipped files and the limit reached in the same error summary. Keep existing attachments and shared text even when no additional file fits.

### 2. Choose the destination and fill the composer

1. Route incoming shares through a request coordinator owned by [BYOKchatApp](../../BYOKchat/App/BYOKchatApp.swift). Hold the request through startup until [AppRootView](../../BYOKchat/App/AppRootView.swift) is ready, active and past onboarding and age checks. Keep it available through required provider setup.
2. Determine the destination from the screen active when the share arrived. On return to an open chat, including a project chat, reuse its composer and preserve its provider, model and project settings. On cold launch or from a non-chat screen, open a new standalone chat with the usual defaults. Ignore any conversation restored during startup or selected behind Settings. Bind the request to the destination before importing.
3. Process shares in arrival order. Wait for [ChatView](../../BYOKchat/Features/Chats/ChatView.swift) to finish restoring the draft and any in-progress imports. If the user switches chats during import, cancel the import and explain that the destination changed. Recheck capacity against the latest composer contents immediately before applying the share so edits made during import survive. Append text or URLs after a blank line when the draft already contains text. Append validated files after existing attachments in selection order.
4. Acknowledge the request only after the composer owns the content. Release temporary copies and prevent duplicate insertion on later activations. Leave the existing [Send action](../../BYOKchat/Features/Chats/ChatView+Content.swift) entirely under user control.

## Verification before release

- [ ] Check actual share-sheet placement and setup steps on an iPhone. Verify Safari, Notes, Photos and Files with the app closed, backgrounded and already active.
- [ ] For the native prototype, force a failed handoff, retry and cancel. Verify expired, unknown and already claimed request IDs cannot populate the composer. Check that an ordinary launch never imports abandoned content.
- [ ] Share on cold launch, from Settings over a chat and from Library. Verify each opens a new standalone chat and leaves the previous conversation untouched. Resume an open project chat and verify the share stays in that chat.
- [ ] Compare sharing and direct attachment for multiple images, a mixed file selection, a PDF, a text file, an unfamiliar file extension, an empty file and a folder.
- [ ] Share a Safari link with a query string and fragment. Verify the complete URL appears once as editable text and BYOK Chat makes no page, preview or provider request during import.
- [ ] Share four small valid files and one file over 20 MiB. Verify the four appear in order and the error identifies the oversized file. Repeat with all files unreadable and confirm the existing draft stays intact.
- [ ] With seven attachments and room for more bytes, share three small files. Verify the first is added, the other two are reported, and all seven originals remain.
- [ ] With 35 MiB already attached and two slots free, share a 6 MiB file followed by a 5 MiB file. Verify the first is skipped and the second brings the total to exactly 40 MiB.
- [ ] Check an ongoing import, switching chats mid-import, a project chat, model incompatibility and incomplete onboarding. Confirm existing work survives cancellation.
- [ ] Check consecutive shares, repeated scene activations, oversized files, inaccessible files and interrupted imports. Verify one insertion per request and temporary-file cleanup.

These checks are planned. Keep any CI runs manual.
