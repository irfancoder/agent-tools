# crew: the A/B/C ablation eval (runbook)

Step 6 of [crew Execution Plan 2](crew_execution_plan_2_cli_tick_watchdog_fast_gate_audit_plan.md).
It decides which of the remaining text in [crew-inventory.md](crew-inventory.md)
earns its place. This page is how to run it. Nothing here runs on its own.

## What you need first

- **Two real features** for one agent-kit repo: one backend or risky feature
  (money, auth, a migration), one UI feature. Each needs:
  - a 0–100 rubric, written before any run (what a full-marks result does);
  - probe tests: automated tests the agents never see, run against each
    result afterwards (stress, edge and regression cases).
- **The repo pinned** to one commit with an agreed goal, `.agent/` plan and
  feature list holding just those two features, the same for every run.
  Answer the lead's kickoff from a fixed answer sheet.
- **The usage budget.** 3 conditions × 2 features × 3 replicates is 18 runs.

## The conditions

Each is a build of `crew` that differs from the others in agent-facing text
and in how the crew is routed.

| | What | How to run it |
| --- | --- | --- |
| A | Current 4-agent crew: LLM heartbeat, `/code-review`, the synchronous gate, all UI and stack prose | `nix run github:irfancoder/agent-tools/v0.4.4#crew -- start <repo>` |
| B | Lead + builder pool + reviewer pool, `crew tick`, the two-stage gate, the slices and `ui-addon.md` | the release with this change, `crew start <repo>` |
| C | B with no skills and no addon: `ui-addon.md` empty, no `/simplify`, no `/impeccable` | B's release with `crew/roles/ui-addon.md` emptied and the `/simplify` and `/impeccable` lines removed from `build-new.md` (a branch like team's `eval/team-condition-c`) |

## Each run

1. A fresh clone of the repo at the pinned commit, and a crew folder of its
   own (`crew remove` the last one), so no run sees another's branches,
   crew-state or jobs. Delete the remote `crew-state` branch between runs.
2. Note the start time. `crew start <repo>`, then paste the kickoff answers.
3. When STATUS is DONE or BLOCKED (or 6 hours pass), note the end time and
   collect:
   - `crew usage <repo> --since <start> --until <end>` and `crew times <repo>`:
     tokens, cost, reviews and wall-clock by role;
   - the transcripts for that window (`crew usage` lists where);
   - `git diff <pinned>..origin/main` and the built app;
   - the probe tests' results on main;
   - from the crew folder: `heartbeat.log` (gate stalls, watchdog lines,
     merges) and `jobs/` (rebase count: merges with a "rebase on" step).
4. `crew stop <repo>`, `crew remove <repo>`.

## Leak audit

For every run, from its transcripts: which files and skills were actually
opened or invoked (Read of `ui-addon.md`, `DESIGN.md`,
`SECURITY_CHECKLIST.md`; Skill calls to `/simplify`, `/code-review`,
`/impeccable`). Text that sits in a prompt and is never used counts as
unused, whatever the score.

## Blinded grading

Strip branch names, commit SHAs, PR comments, crew-state and agent metadata
from each diff. Give a separate judge model only the diff, the built app, the
feature, the rubric and the probe results, in random order, labelled 1–18.
Keep the label-to-run key out of the judge's reach until every score is in.

## Prune rule (pre-registered)

> Drop the larger text set unless its median blinded judge score beats the
> smaller set by at least +2 points (0–100), or it catches a critical defect
> without raising token burn by more than 15%.

Compare B against A (does the old prose and the LLM heartbeat earn their
place?) and C against B (do the addon and the skills?).

## Scorecard

| Condition | Median score | Total tokens | Wall-clock | Gate stalls | Rebases | Critical defects |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | | | | | | |
| B | | | | | | |
| C | | | | | | |

Then two lists:

1. **Unused text**: every doc, rule or skill never opened, or that didn't
   move the score. Delete it.
2. **Recurring failures**: each defect that got through in B or C becomes a
   test or a `crew gate` check. Never new prose.
