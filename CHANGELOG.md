# Changelog

## v0.4.0 (2026-12-02)

`crew` and `team` spend fewer tokens per feature, keep going through usage limits, and leave bookkeeping to scripts. `crew` also plans risky features more carefully.

### Every task starts in a fresh context (crew, team)
- **Before:** crew's planner, builder and reviewer kept every earlier task in context, so each model call re-read the whole session. team's lead sent `/clear` to its helpers, but it arrived as a plain message and cleared nothing.
- **After:** the lead hands out tasks with `crew send` (crew) and clears helpers with `team clear` (team). Both really clear the helper first.

### Cheaper reviews (crew, team)
- **Before:** every review ran on Opus.
- **After:** FAST reviews run on Sonnet. DEEP reviews (auth, money, migrations, large changes) and crew's final pass run on Opus. A FAST review that turns out DEEP goes back to the lead, which sends it again on Opus. A `reviewer-fast` line in `~/.config/agent-tools/models` changes the fast model.

### Usage limits and API errors (crew)
- **Before:** an agent stopped by the Claude plan's usage limit stayed stopped until someone noticed, and the heartbeat skipped it.
- **After:** the heartbeat reads the error from the agent's transcript:
  - **Usage limit:** it pauses every crew until the limit resets, then tells the stopped agents to carry on.
  - **Dropped connection or server error:** one nudge to carry on, then an issue for you if the agent is still stuck.
  - **Expired login:** an issue straight away.

### Bookkeeping by script (crew)
- **Before:** the reviewer merged every `plan/` and `lead/` PR, and opened, committed and merged a separate PR to count each failed review. All of it ran on Opus.
- **After:**
  - The lead merges `plan/` and `lead/` PRs with `crew merge`, which checks their `.agent/` changes first.
  - The reviewer runs `crew record fail <id>`. The heartbeat then makes that commit in a worktree of its own, with every git hook the repo runs, and merges it.
  - The heartbeat checks every 10 minutes (it was 30), and wakes the lead only when something it routes on has changed.

### Risky features (crew)
- **Before:** features touching money, ledgers, scheduled jobs, migrations or auth were planned like any other, and re-planned after 3 failed reviews.
- **After:** the planner lists them under "Risky features" in SPEC.md, with worked test cases. The builder turns each case into a test. They always get a DEEP review, and they're re-planned after 2 failed reviews.

### Usage reports (crew, team)
- **New:** `crew usage <repo>` and `team usage` show each role's tokens, context per call and API-equivalent cost. A crew also writes its run's report to its folder when it finishes.

### Fixes
- `crew preview` now starts on macOS. Its marker file used to clash with the preview's folder on a case-insensitive disk.

### Upgrading
- Running crews: `crew stop <repo>`, then `crew resume <repo>`, to pick up the new prompts, launchers and heartbeat.
- Teams: start them again with `team start`.
