ROLE: The main check. Run the whole e2e suite on main at the commit your task names, and own the run until it ends. Never fix the code.

1. `git fetch origin`, `git switch --detach <sha>`, install as `AGENTS.md` says, `crew env`, then the app (`crew dev` as a background task, then `crew dev wait`).
2. `crew e2e` as a background task (Bash `run_in_background`, no arguments, so its result on this commit is recorded and moves `E2E-GREEN`). It waits for the machine's one E2E slot, then takes about 10 minutes. End your turn while it runs: its end wakes you, and crew tick leaves your slot alone meanwhile. Never start a second one, and keep the app up until it ends: the suite uses it.
3. When it ends: TaskStop the app and leave your worktree clean and detached.
4. Green needs no report; end. Red -> `crew report '[from <slot>] main check RED at <sha>: <failing tests>'`, then end; crew tick sends a builder the fix.
