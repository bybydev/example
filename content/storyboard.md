# Storyboard — Agent Sandboxing Explained

Developers familiar with shell approvals · 1920×1080 · 30 fps · roughly eight minutes.
Cyan process paths, emerald allowed operations, rose denials and amber decisions. Reveal only on cue, keep final beats visible. Sources numbered in the plan.

### Per-Chapter Word Budget Summary

| Chapter | ID | Paragraphs | Focus | Target Words | Est. Time |
| --- | --- | --- | --- | ---: | ---: |
| Two good results | `01-hook` | 1, 2 | Explain why a denied read can be a success | 95 | 0:33 |
| What you approved | `02-one-click` | 3, 4, 5 | Distinguish instructions, approval and enforcement | 176 | 1:00 |
| Follow the process | `03-follow-the-process` | 6, 7, 8 | Trace access through a process tree | 202 | 1:09 |
| What can leave | `04-what-can-leave` | 9, 10, 11 | Separate read access from network access | 195 | 1:07 |
| The shared folder | `05-the-shared-folder` | 12, 13 | Show the consequence of a writable mount | 144 | 0:49 |
| Another route to the same file | `06-another-route` | 14, 15, 16 | Identify the enforcement point for each tool | 207 | 1:11 |
| Before you approve | `07-before-you-approve` | 17, 18 | Make a narrow exception for a missing package | 134 | 0:46 |
| The takeaway | `08-outro` | 19, 20 | Recap and close separately | 96 | 0:33 |

---

## Chapter 01 — Two good results (`01-hook`, paragraphs: 1, 2)

**Goal:** Explain why a denied read can be a success.

- **Paragraph 1 — Test complete *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Your coding agent just finished running the tests. Every single one passed. You open the report, scroll down a few lines, and see a message in bright red. Permission denied. Something tried to read your private notes. And that red line might be the best news on the screen."*
  - **Visuals & Choreography:** Start centered on terminal showing 42 tests passed. Glide left to reveal green output row. Reframe around rose private file row.
  - **Motion & `cueFrame` cues:** On `"report"` → green output row. On `"denied"` → rose private file row with `pop-in`.

- **Paragraph 2 — One click *(Spacious Thesis)*:**
  - **Voiceover:** *"You clicked allow once. So who decided that writing a test result was fine, but reading a file was off limits? To understand what an agent sandbox actually does, follow that one click all the way down to the program that tried to open your notes."*
  - **Visuals & Choreography:** Start centered on centered approval button. Glide left to reveal fork into two operations. Reframe around outline around runner.
  - **Motion & `cueFrame` cues:** On `"decided"` → fork into two operations. On `"sandbox"` → outline around runner with `pop-in`.

> **Brand sting** — after `01-hook` · 2.0s · silent (no voiceover) · configured in video.config.json

## Chapter 02 — What you approved (`02-one-click`, paragraphs: 3, 4, 5)

**Goal:** Distinguish instructions, approval and enforcement.

- **Paragraph 3 — An innocent request *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Imagine you asked the agent to investigate a flaky test. The project guide suggests collecting diagnostics with a helper program. That sounds reasonable. But anybody who can change the guide can influence what the agent does next. When somebody plants instructions in material the agent reads to steer it away from your goal, that's a prompt injection. Here we'll assume the agent takes the suggestion."*
  - **Visuals & Choreography:** Start centered on project README. Glide left to reveal underline the collection request. Reframe around amber arrow into agent.
  - **Motion & `cueFrame` cues:** On `"diagnostics"` → underline the collection request. On `"injection"` → amber arrow into agent with `pop-in`.

- **Paragraph 4 — Two decisions *(Spacious Thesis)*:**
  - **Voiceover:** *"The agent asks to run the test suite with diagnostics enabled. You recognize the command and approve it. That decision lets the program launch. A few seconds later, the helper asks the operating system to open a file. There's a second decision to make now. Can this particular program read that particular file?"*
  - **Visuals & Choreography:** Start centered on large shell request. Glide left to reveal approval stamp. Reframe around clock beside file request.
  - **Motion & `cueFrame` cues:** On `"launch"` → approval stamp. On `"later"` → clock beside file request with `pop-in`.

- **Paragraph 5 — Fewer interruptions *(Spacious Thesis)*:**
  - **Voiceover:** *"You could try asking a human about every operation. Imagine how carefully you'd read the fiftieth prompt. In its own use of Claude Code, Anthropic reported eighty four percent fewer permission prompts with sandboxing. That's a measure of interruptions. It tells us nothing about how many attacks succeeded. So let's see what takes the place of those prompts."*
  - **Visuals & Choreography:** Start centered on cascade of approval windows. Glide left to reveal Anthropic 2025 source label. Reframe around 84% fewer prompts callout.
  - **Motion & `cueFrame` cues:** On `"use"` → Anthropic 2025 source label. On `"fewer"` → 84% fewer prompts callout with `pop-in`.

## Chapter 03 — Follow the process (`03-follow-the-process`, paragraphs: 6, 7, 8)

**Goal:** Trace access through a process tree.

- **Paragraph 6 — Family tree *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"A shell is a program that starts other programs. In our example it starts the test runner, which launches a helper to gather information about the machine. Each running program is called a process. The helper is a child of the runner. If the restrictions only applied to that first shell, we'd have a problem. The program doing the actual reading sits two levels down."*
  - **Visuals & Choreography:** Start centered on single shell node. Glide left to reveal second generation node. Reframe around helper inside cyan outline.
  - **Motion & `cueFrame` cues:** On `"test"` → second generation node. On `"child"` → helper inside cyan outline with `pop-in`.

- **Paragraph 7 — Inside the line *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"In the shell sandbox Anthropic describes for Claude Code, the operating system enforces restrictions that cover scripts and the programs they start. Let's give our imaginary project a very specific set of rules. The tests can read the source code and the packages already on disk. They can write to a dedicated output folder and a temporary directory. Private notes sit outside everything we've made available."*
  - **Visuals & Choreography:** Start centered on tree enclosed by operating system boundary. Glide left to reveal extend border around descendants. Reframe around green writable folder.
  - **Motion & `cueFrame` cues:** On `"scripts"` → extend border around descendants. On `"output"` → green writable folder with `pop-in`.

- **Paragraph 8 — Two file requests *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Watch the first request. The runner opens a new file in the output folder for writing. That matches our rules, so the results get saved. Now the helper looks for a list of recent projects in your personal notebook. The operating system refuses to open it. Our helper records the error and carries on. We get both lines in the terminal without the agent ever having to recognize a bad suggestion."*
  - **Visuals & Choreography:** Start centered on runner holding results. Glide left to reveal report lands in output folder. Reframe around stop sign before private notes.
  - **Motion & `cueFrame` cues:** On `"saved"` → report lands in output folder. On `"refuses"` → stop sign before private notes with `pop-in`.

## Chapter 04 — What can leave (`04-what-can-leave`, paragraphs: 9, 10, 11)

**Goal:** Separate read access from network access.

- **Paragraph 9 — Readable data *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Open the report we just saved. Even with the notebook protected, there's plenty in here you might want to keep private. The paths in a failure message can reveal the names of unreleased projects. A helper that can read those paths might also try to send them to a diagnostics service. Our file rules have already done their job. What handles that outgoing connection?"*
  - **Visuals & Choreography:** Start centered on large mock report. Glide left to reveal highlight internal project paths. Reframe around outbound arrow stops at edge.
  - **Motion & `cueFrame` cues:** On `"names"` → highlight internal project paths. On `"send"` → outbound arrow stops at edge with `pop-in`.

- **Paragraph 10 — Offline tests *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"For this test run, all the packages we need are already on disk. We can work offline and deny outgoing connections. But suppose some part of the job genuinely needs the internet. One design routes connections through a proxy, a program outside the sandbox that checks where each connection is going. Anthropic describes using this approach to limit which sites a shell command can contact."*
  - **Visuals & Choreography:** Start centered on disconnected cable and cached packages. Glide left to reveal closed network gate. Reframe around external destination checkpoint.
  - **Motion & `cueFrame` cues:** On `"offline"` → closed network gate. On `"proxy"` → external destination checkpoint with `pop-in`.

- **Paragraph 11 — What the gate knows *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Picture a package registry, the service your tools contact to download dependencies. You allow a connection to that site. Now imagine the same site also accepts uploads. A rule that checks only the destination sees the same address in both cases. To make a decision about the contents of a request or which operation it performs, you need a check that understands more than the address."*
  - **Visuals & Choreography:** Start centered on package registry node. Glide left to reveal inbound package arrow. Reframe around magnified outbound envelope.
  - **Motion & `cueFrame` cues:** On `"download"` → inbound package arrow. On `"contents"` → magnified outbound envelope with `pop-in`.

## Chapter 05 — The shared folder (`05-the-shared-folder`, paragraphs: 12, 13)

**Goal:** Show the consequence of a writable mount.

- **Paragraph 12 — One underlying file *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"There's a similar surprise with files. Say you put the test suite in a Docker container and share your project folder with it. Docker calls this a bind mount. It gives a program inside the container a view of the same files you see on your computer. Ordinary bind mounts are writable by default. Change a line from inside, hit save, and your editor on the host shows the change too."*
  - **Visuals & Choreography:** Start centered on host editor showing draft text. Glide left to reveal second view linked to same file. Reframe around both panes update together.
  - **Motion & `cueFrame` cues:** On `"share"` → second view linked to same file. On `"save"` → both panes update together with `pop-in`.

- **Paragraph 13 — Protect the source *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Let's replay that edit with the source folder mounted as read only. This time the system rejects the change. The tests can still read every file we've shared, so any secrets in there are still exposed to the program. We keep those out of the shared folder and give the runner a separate place to write its report. Even then, a program that can write the report can put misleading results in it."*
  - **Visuals & Choreography:** Start centered on linked editors. Glide left to reveal rose rejected edit. Reframe around emerald report tray.
  - **Motion & `cueFrame` cues:** On `"rejects"` → rose rejected edit. On `"separate"` → emerald report tray with `pop-in`.

## Chapter 06 — Another route to the same file (`06-another-route`, paragraphs: 14, 15, 16)

**Goal:** Identify the enforcement point for each tool.

- **Paragraph 14 — Predict the result *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Back to our private notebook. We know what happened when the shell helper asked for it. Keep the file, the agent, and your original instructions exactly the same. Just switch tools. This time the agent uses a built in file reader to open the notebook directly. Can you predict the result? Take a moment and trace the path from that tool to the file."*
  - **Visuals & Choreography:** Start centered on original terminal denial. Glide left to reveal branch toward built-in Read. Reframe around question mark over notebook.
  - **Motion & `cueFrame` cues:** On `"switch"` → branch toward built-in Read. On `"predict"` → question mark over notebook with `pop-in`.

- **Paragraph 15 — Outside the shell *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"In Claude Code, the built in reader runs in the application itself. Its path goes around the shell sandbox. Claude Code uses its own permission rules and mode to decide what the reader can access. If those allow the read and the application has access, the agent can see the notes. To keep that file private, check both paths. A denial on the first tells you very little about the second."*
  - **Visuals & Choreography:** Start centered on split paths to notebook. Glide left to reveal highlight bypassing tool path. Reframe around independent permission gate.
  - **Motion & `cueFrame` cues:** On `"around"` → highlight bypassing tool path. On `"rules"` → independent permission gate with `pop-in`.

- **Paragraph 16 — Scoped credentials *(Full-Canvas Diagram)*:**
  - **Voiceover:** *"Sometimes you can put a decision right next to the service that understands it. Take the hosted version of Claude Code that Anthropic described in its engineering post. When the agent pushes code, a proxy checks the repository and branch. It can reject a push to the wrong place before attaching the real Git Hub credential. The program inside gets a limited way to publish changes while the broader authority stays outside."*
  - **Visuals & Choreography:** Start centered on hosted Git client. Glide left to reveal proxy checks destination and branch. Reframe around key appears beyond gate.
  - **Motion & `cueFrame` cues:** On `"branch"` → proxy checks destination and branch. On `"credential"` → key appears beyond gate with `pop-in`.

## Chapter 07 — Before you approve (`07-before-you-approve`, paragraphs: 17, 18)

**Goal:** Make a narrow exception for a missing package.

- **Paragraph 17 — A real exception *(Spacious Thesis)*:**
  - **Voiceover:** *"Now the tests stop because a package is missing. The agent asks for internet access. Before you click, ask which program needs it. Could you fetch the missing package in a separate step? In our example, we give the downloader access to the approved registry and a place to store the package. It has no reason to read the notebook or hold a publishing key."*
  - **Visuals & Choreography:** Start centered on missing package message. Glide left to reveal isolated download lane. Reframe around one approved endpoint.
  - **Motion & `cueFrame` cues:** On `"fetch"` → isolated download lane. On `"registry"` → one approved endpoint with `pop-in`.

- **Paragraph 18 — Review the result *(Spacious Thesis)*:**
  - **Voiceover:** *"Once the package is available, close that network path and repeat the tests offline. Check what actually changed. If your agent also had permission to edit code, review the diff. Did it repair the bug, or did it quietly remove the assertion that caught it? Both changes could turn a failing test green. Even perfect enforcement of the file rules would let either edit through in a writable project."*
  - **Visuals & Choreography:** Start centered on cached package beside runner. Glide left to reveal remove network lane. Reframe around expand reviewed changes.
  - **Motion & `cueFrame` cues:** On `"close"` → remove network lane. On `"diff"` → expand reviewed changes with `pop-in`.

## Chapter 08 — The takeaway (`08-outro`, paragraphs: 19, 20)

**Goal:** Recap and close separately.

- **Paragraph 19 — Trace the path *(Spacious Thesis)*:**
  - **Voiceover:** *"That green line and that red line make sense together now. The test runner could write where we allowed it to. The helper couldn't read our notes. When you evaluate a sandbox, pick a resource you care about, trace every tool that can reach it, and find the check on each path."*
  - **Visuals & Choreography:** Start centered on two original terminal results. Glide left to reveal highlight output path. Reframe around zoom out to both gates.
  - **Motion & `cueFrame` cues:** On `"allowed"` → highlight output path. On `"tool"` → zoom out to both gates with `pop-in`.

- **Paragraph 20 — Spokio Studio *(Spacious Thesis)*:**
  - **Voiceover:** *"If this helped you understand agent sandboxing, give the video a like and subscribe to Spokio Studio. Which permission would you check first on your own machine? Leave a comment and tell us why. Thanks for watching, and see you in the next one."*
  - **Visuals & Choreography:** Start centered on OutroScene. Glide left to reveal engagement icons. Reframe around speech bubble.
  - **Motion & `cueFrame` cues:** On `"like"` → engagement icons. On `"comment"` → speech bubble with OutroScene audio only.
