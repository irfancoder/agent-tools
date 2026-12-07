# crew: inventory of agent-facing text

Step 1 of [crew Execution Plan 2](crew_execution_plan_2_cli_tick_watchdog_fast_gate_audit_plan.md):
every file crew's agents read, its size, and where each kind of claim in it
went. Sizes are bytes, as `wc -c` counts them. "This crew" (the facts crew
appends: paths, ports, slots) is about 700 bytes in every prompt, before and
after, and isn't counted.

## Files

Before, every agent carried the whole preamble and its whole role, for every
task. After, a slot carries the 6-line preamble and the one slice for its
task; the UI addon is appended only for a UI feature.

| File | Before (v0.4.4) | After | Loaded |
| --- | ---: | ---: | --- |
| `crew/roles/preamble.md` | 6,698 | 670 | every agent, always |
| `crew/roles/lead.md` | 11,522 | split | was the lead, always |
| `lead-kickoff.md` | (new) | 1,662 | the lead, until KICKOFF |
| `lead-runtime.md` | (new) | 2,425 | the lead, when `crew tick` wakes it |
| `crew/roles/planner.md` | 3,442 | deleted | was the planner, always; the lead plans |
| `crew/roles/builder.md` | 5,828 | split | was the builder, always |
| `build-new.md` | (new) | 1,846 | a builder, on a new feature or `fix/` |
| `build-fix.md` | (new) | 939 | a builder, after a failed gate, review or merge |
| `crew/roles/reviewer.md` | 11,267 | split | was the reviewer, always |
| `review-full.md` | (new) | 1,398 | a reviewer, a full review |
| `review-delta.md` | (new) | 938 | a reviewer, a re-review |
| `review-final.md` | (new) | 479 | a reviewer, the final pass |
| `ui-addon.md` | (new) | 452 | appended to a slice for a UI feature (and kickoff, when the repo has DESIGN.md) |

Per agent, the largest prompt it can have at once:

| Agent | Before | After | |
| --- | ---: | ---: | ---: |
| lead | 18,220 | 3,095 (runtime) | −83% |
| planner | 10,140 | — | gone |
| builder | 12,526 | 2,968 (build-new + UI) | −76% |
| reviewer | 17,965 | 2,520 (review-full + UI) | −86% |
| **The crew at once** | **58,851** (4 agents) | **11,551** (lead, 2 builders, 1 reviewer) | −80% |

The bigger cut isn't in the table: the lead's 10-minute LLM heartbeat is gone.
Before, each beat cleared the lead and re-read its 18 KB prompt, main, the
PR list and every crewmate's state to route one step. Now `crew tick` does
that routing with no tokens, and the lead runs only for an exception.

Skills: `/code-review` is dropped (the reviewer's own read is the bug hunt,
and the gate runs the mechanical checks); `/simplify` stays, over ~300 lines
only; `/impeccable` is in `ui-addon.md` only, and its detector runs in the
gate.

## Claims, by bucket

**1. Restates code, types or the repo's own docs: deleted.**

| Claim (where) | Why it goes |
| --- | --- |
| The crew's story, who the roles are, the owner's name (preamble) | The slice's ROLE line says what the agent needs |
| `.agent/` layout, PROGRESS/DECISIONS merge rules (preamble) | AGENTS.md, which is authoritative and which every slice reads |
| Ticket states as PR states (preamble) | crew tick routes on them; no agent needs the table |
| Usage-limit mechanics (preamble) | `crew hook` refuses every tool call while paused; one line remains |
| Allowlist explanations (preamble) | The settings refuse; nothing to explain |
| The adopted-repo stack caveats (preamble) | "layout" under "This crew" and AGENTS.md |

**2. Mechanically enforceable: moved into crew, then deleted.**

| Claim (where) | Now |
| --- | --- |
| The HEARTBEAT pass: fetch, status, PR list, routing rules a–c (lead) | `crew tick` (`tick_builds`, `tick_reviews`, `tick_bookkeeping`) |
| Fixes before new work; at most 2 open `feat/` PRs (lead) | `next_build_jq`: failing work first; a cap of builders + 1 |
| Re-plan due: every 2 attempts, or SPEC (lead) | `crew verdict` records attempts and the spec flag on crew-state; the tick wakes the lead with `RE-PLAN <id>` |
| Questions: find open ones, the owner's comments on their issues (lead) | `tick_lead_checks`: `QUESTION` and `ANSWER?` events; answered ones go back to the builder with `Answers:` |
| 2-hour stall, 3 repeated failures (lead) | `tick_lead_checks`: `STALL`, `REPEATED FAILURE` |
| DONE check preconditions (lead) | `tick_lead_checks`: `DONE CHECK` once nothing is left and no slot or job is busy |
| Merge plan/lead PRs (lead) | the tick runs `crew merge` on any ready one |
| Gate the PR, read its log (lead, reviewer) | the builder's `crew gate` on its head: check-features, hooks or unit tests, the PR's own e2e and the smoke tests, impeccable detect |
| FAST/DEEP tier: Risky features, sensitive paths, LOC (reviewer step 1) | `gate_route`; the review is sent with its tier, on its model |
| Re-review or full: `Reviewed:` sha, range-diff, the triggers (reviewer) | `gate_route`'s scope, from crew-state's reviewed commit |
| Merge, `crew agent pass`, the chore commit (reviewer) | `crew verdict --pass` queues the serial merge; it sets passes on crew-state |
| `crew record fail`, the clerk's review/ PRs (reviewer) | crew-state: no PR at all |
| MAIN CHECK, e2e-green (reviewer) | the tick sends an idle slot the main check (`e2e-main`); its `crew e2e` moves e2e-green on crew-state |
| SUITE (Risky feature or sensitive path) waits for the whole e2e suite (reviewer) | the reviewer runs `crew e2e` on the head; `crew verdict --pass` needs it green |
| One heavy e2e run at a time (implicit) | the e2e lock (`crew e2e`) |
| Detach and free a branch for another worktree (implicit) | `free_branch` before each dispatch |
| A gate that dies or hangs (none) | the watchdog: kill, retry once, then `CRASHED` to the lead |

**3. Judgment calls: kept, in the slice that needs them.**

Agreeing the goal and writing the plan (lead-kickoff); answering, re-planning,
blocking, diagnosing a stall and the DONE report (lead-runtime); building to
the spec, tests that can fail, the CONTRACT (build-new); fixing only the
defects, disputing with evidence (build-fix); the browser walk, the bug hunt,
`(spec)`, the security pass on deep (review-full, review-delta); walking the
journeys (review-final); the UI rules (ui-addon). These are the candidates
the eval ([crew-eval.md](crew-eval.md)) keeps or prunes.
