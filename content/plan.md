# Agent Sandboxing Explained

Auto mode approved · Spokio Studio

## The question

When you let a coding agent run the tests, what else have you let it do?

Follow a test runner from the agent's request to the operating system. A sandbox limits what the process can reach even if the agent makes a bad decision. Its protection depends on which actions go through it, which resources are exposed and which permissions those resources carry. End by giving viewers a way to audit their own setup.

The practical tension is approval fatigue. Anthropic reported 84% fewer permission prompts in its internal Claude Code use in October 2025 [1]. A team can let routine work proceed inside a defined boundary and reserve human attention for exceptions. The figure measures interruptions only. No inference about attack rates, productivity or expected results elsewhere.

## Audience and depth

Developers who have clicked “Allow” for a shell command. Assume familiarity with repositories, tests and diffs. Explain child processes as programs launched by other programs, a bind mount as a host folder made visible inside a container, and a proxy as an intermediary that checks destinations. No kernel background needed.

## Opening and payoff

Open on a green test result and a red “Permission denied” in the same terminal. Both are good news. A fictional test helper wrote a report but failed to read a private file outside the project. Freeze on the single approval the developer gave. Who decided which operation could succeed?

Use two short paragraphs of roughly 50 words each. Cut to the configured two-second brand sting after the question. Return to the identical terminal in chapter six and change only the tool used to request the file. Let viewers predict the result before revealing the separate permission check.

## Chapter arc

Budget 1,400 words at 175 words per minute, about 8 minutes of speech plus the sting. Spend the most time tracing the process and replaying the permissions. Keep the implementation comparison brief so the audience can follow one example throughout.

| Chapter | Story and visual action | Words | Speech | Paragraphs |
| --- | --- | ---: | ---: | ---: |
| 01-hook | Green test, red file read, one approval | 100 | 0:34 | 2 |
| 02-one-click | A repository note suggests collecting diagnostics. Explain how untrusted text can influence a decision. Separate the request, human approval and runtime enforcement. [1] | 175 | 1:00 | 3 |
| 03-follow-the-process | Expand the shell into runner and helper. Trace the report write and blocked read through inherited restrictions. Show where the operating system intervenes. [1] | 245 | 1:24 | 3 |
| 04-what-can-leave | The report itself contains internal paths. Trace a denied upload, then allow a package registry for downloads. Explain why a permitted destination alone says little about the contents sent. [1] | 210 | 1:12 | 3 |
| 05-the-shared-folder | Switch to a Docker example. Edit a file in a writable bind mount and show the host copy change. Replay with a read-only mount and separate writable output. [3] | 175 | 1:00 | 2 |
| 06-another-route | Return to the private file. Compare a sandboxed shell with Claude Code’s built-in Read tool. Trace its own permission rules. Show how a separate Git proxy can restrict a push by branch. [2, 1] | 245 | 1:24 | 3 |
| 07-before-you-approve | Apply the checklist to a legitimate request for a missing dependency. Identify the program, files, destinations and credentials involved. Prefer a narrow exception and review the resulting diff. | 150 | 0:51 | 2 |
| 08-outro | Recap the two terminal results. Separate Spokio Studio CTA asking which permission viewers would check first. | 100 | 0:34 | 2 |

Every paragraph must stay under 40 seconds. Aim for 60–90 words in the body. Keep the recap and CTA separate and evergreen.

## Rules for the example

Use a fictional policy throughout the terminal demo. Show it before revealing the outcomes. These are proposed settings for this task, independent of any product defaults.

| Resource | Test helper access | Reason |
| --- | --- | --- |
| Project source and cached dependencies | Read only | Run an existing test suite |
| Dedicated output and temporary folders | Read and write | Save reports and scratch files |
| Private notes outside the project | Denied | Irrelevant to testing |
| Outbound network | Denied during tests | Dependencies already cached |
| Publishing credentials | Absent | No release requested |

For the dependency exception, grant the separate fetch operation access to the approved registry, then return to offline testing. Keep secrets out of readable folders. Read-only access still exposes contents. A writable output can still contain a misleading report. Review artifacts before trusting them.

Explain that process isolation cannot ensure correct reasoning or safe edits inside writable paths. Treat the Docker example as a separate illustration of file sharing. Keep the local Claude Code shell example distinct from the hosted Git proxy design. Skip exploit walkthroughs, installation commands, container versus virtual machine rankings and vendor comparisons. None helps predict the outcome of this test run.

## Visual and voice direction

Use a calm debugging walkthrough. Keep the agent on the left, a process tree in the center and resources on the right. Draw the boundary around the sandboxed process tree. Move one labeled request at a time. Pair color with a check, stop sign or question mark and explicit Allow, Deny or Ask text. For the second route, pull back to reveal the built-in tool outside that outline. Pause on “Which rule applies?” before lighting its permission check.

Use original terminal mockups, a two-pane host and container folder view, and a small source-labeled 84% callout in chapter two. No fabricated benchmark chart, logos or equations needed. Use the default English voice. Speak “read only” → caption “read-only” when adjectival, “Git Hub” → “GitHub”, “O S” → “OS”. Say “operating system” on first use. Keep paths on screen and refer to files by purpose in speech.

## Primary sources

1. [Anthropic engineering, Beyond permission prompts, October 20, 2025](https://www.anthropic.com/research/claude-code-sandboxing) documents the internal prompt reduction, subprocess coverage, filesystem and network controls, external domain proxy and hosted Git credential handling.
2. [Claude Code documentation, Sandboxing](https://code.claude.com/docs/en/sandboxing) distinguishes sandboxed Bash commands from built-in file tools governed by permission rules and mode. Recheck this product-specific distinction before publication.
3. [Docker Engine documentation, Bind mounts](https://docs.docker.com/engine/storage/bind-mounts/) explains default host write access through bind mounts and the read-only option.
