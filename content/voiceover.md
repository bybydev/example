Your coding agent just finished running the tests. Every single one passed. You open the report, scroll down a few lines, and see a message in bright red. Permission denied. Something tried to read your private notes. And that red line might be the best news on the screen.

You clicked allow once. So who decided that writing a test result was fine, but reading a file was off limits? To understand what an agent sandbox actually does, follow that one click all the way down to the program that tried to open your notes.

Imagine you asked the agent to investigate a flaky test. The project guide suggests collecting diagnostics with a helper program. That sounds reasonable. But anybody who can change the guide can influence what the agent does next. When somebody plants instructions in material the agent reads to steer it away from your goal, that's a prompt injection. Here we'll assume the agent takes the suggestion.

The agent asks to run the test suite with diagnostics enabled. You recognize the command and approve it. That decision lets the program launch. A few seconds later, the helper asks the operating system to open a file. There's a second decision to make now. Can this particular program read that particular file?

You could try asking a human about every operation. Imagine how carefully you'd read the fiftieth prompt. In its own use of Claude Code, Anthropic reported eighty four percent fewer permission prompts with sandboxing. That's a measure of interruptions. It tells us nothing about how many attacks succeeded. So let's see what takes the place of those prompts.

A shell is a program that starts other programs. In our example it starts the test runner, which launches a helper to gather information about the machine. Each running program is called a process. The helper is a child of the runner. If the restrictions only applied to that first shell, we'd have a problem. The program doing the actual reading sits two levels down.

In the shell sandbox Anthropic describes for Claude Code, the operating system enforces restrictions that cover scripts and the programs they start. Let's give our imaginary project a very specific set of rules. The tests can read the source code and the packages already on disk. They can write to a dedicated output folder and a temporary directory. Private notes sit outside everything we've made available.

Watch the first request. The runner opens a new file in the output folder for writing. That matches our rules, so the results get saved. Now the helper looks for a list of recent projects in your personal notebook. The operating system refuses to open it. Our helper records the error and carries on. We get both lines in the terminal without the agent ever having to recognize a bad suggestion.

Open the report we just saved. Even with the notebook protected, there's plenty in here you might want to keep private. The paths in a failure message can reveal the names of unreleased projects. A helper that can read those paths might also try to send them to a diagnostics service. Our file rules have already done their job. What handles that outgoing connection?

For this test run, all the packages we need are already on disk. We can work offline and deny outgoing connections. But suppose some part of the job genuinely needs the internet. One design routes connections through a proxy, a program outside the sandbox that checks where each connection is going. Anthropic describes using this approach to limit which sites a shell command can contact.

Picture a package registry, the service your tools contact to download dependencies. You allow a connection to that site. Now imagine the same site also accepts uploads. A rule that checks only the destination sees the same address in both cases. To make a decision about the contents of a request or which operation it performs, you need a check that understands more than the address.

There's a similar surprise with files. Say you put the test suite in a Docker container and share your project folder with it. Docker calls this a bind mount. It gives a program inside the container a view of the same files you see on your computer. Ordinary bind mounts are writable by default. Change a line from inside, hit save, and your editor on the host shows the change too.

Let's replay that edit with the source folder mounted as read only. This time the system rejects the change. The tests can still read every file we've shared, so any secrets in there are still exposed to the program. We keep those out of the shared folder and give the runner a separate place to write its report. Even then, a program that can write the report can put misleading results in it.

Back to our private notebook. We know what happened when the shell helper asked for it. Keep the file, the agent, and your original instructions exactly the same. Just switch tools. This time the agent uses a built in file reader to open the notebook directly. Can you predict the result? Take a moment and trace the path from that tool to the file.

In Claude Code, the built in reader runs in the application itself. Its path goes around the shell sandbox. Claude Code uses its own permission rules and mode to decide what the reader can access. If those allow the read and the application has access, the agent can see the notes. To keep that file private, check both paths. A denial on the first tells you very little about the second.

Sometimes you can put a decision right next to the service that understands it. Take the hosted version of Claude Code that Anthropic described in its engineering post. When the agent pushes code, a proxy checks the repository and branch. It can reject a push to the wrong place before attaching the real Git Hub credential. The program inside gets a limited way to publish changes while the broader authority stays outside.

Now the tests stop because a package is missing. The agent asks for internet access. Before you click, ask which program needs it. Could you fetch the missing package in a separate step? In our example, we give the downloader access to the approved registry and a place to store the package. It has no reason to read the notebook or hold a publishing key.

Once the package is available, close that network path and repeat the tests offline. Check what actually changed. If your agent also had permission to edit code, review the diff. Did it repair the bug, or did it quietly remove the assertion that caught it? Both changes could turn a failing test green. Even perfect enforcement of the file rules would let either edit through in a writable project.

That green line and that red line make sense together now. The test runner could write where we allowed it to. The helper couldn't read our notes. When you evaluate a sandbox, pick a resource you care about, trace every tool that can reach it, and find the check on each path.

If this helped you understand agent sandboxing, give the video a like and subscribe to Spokio Studio. Which permission would you check first on your own machine? Leave a comment and tell us why. Thanks for watching, and see you in the next one.
