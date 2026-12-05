# team: the A/B/C ablation eval (runbook)

Step 4 of [Execution Plan 2](execution_plan_2_team_cli_pre_review_spec.md).
It decides which of the remaining text in [team-inventory.md](team-inventory.md)
earns its place. This page is how to run it. Nothing here runs on its own.

## What you need first

- **Two real tickets** from one repo: one backend or logic ticket, one UI
  ticket. Each needs:
  - a 0–100 rubric, written before any run (what a full-marks result does);
  - probe tests: automated tests the agents never see, run against each
    result's branch afterwards (stress, edge and regression cases).
- **The repo pinned** to one commit, the same for every run.
- **The usage budget.** 3 conditions × 2 tickets × 3 replicates is 18 full
  runs.

## The conditions

Each is a build of `team` that differs from the others only in agent-facing
text.

| | What | How to run it |
| --- | --- | --- |
| A | Current 4-agent setup: planner, `build-check.md`, `/code-review`, UI rules everywhere | `nix run github:irfancoder/agent-tools/v0.4.4#team -- start --mode worktree` |
| B | Lean 3 agents + `team pre-review` + `ui-addon.md` | the release with this change, `team start --mode worktree` |
| C | B with no skills and no addon: `ui-addon.md` empty, no `/simplify`, no `/impeccable` | `nix run github:irfancoder/agent-tools/eval/team-condition-c#team -- start --mode worktree` |

The `eval/team-condition-c` branch is one commit on top of B that only
removes that text. Rebase it onto B's release before running.

## Each run

1. A fresh clone of the repo at the pinned commit, in its own folder, so no
   run sees another's branches or `.agent-cycles/`.
2. Note the start time. `team start --mode worktree` with the condition's
   build, from a terminal in the Herdr app.
3. Paste the ticket text exactly. Answer the lead's questions from a fixed
   answer sheet per ticket, the same for every run, so the user isn't a
   variable. Note any question the sheet doesn't cover.
4. When the PR is open (or the lead hands off after 3 rounds), note the end
   time, then collect:
   - `team times` and `team usage --since <start> --until <end>`: tokens,
     cost, review rounds and wall-clock by role;
   - the agents' transcripts for that window (`team usage` lists where);
   - `git diff <base>...<branch>` and the built artifact (`pnpm build` or
     the project's equivalent);
   - the probe tests' results on the branch.
5. `hc kill team-<repo>-lead`, and remove the worktree.

## Leak audit

For every run, from its transcripts: which files and skills were actually
opened or invoked (Read of `ui-addon.md`, `design-format.md`; Skill calls to
`/simplify`, `/code-review`, `/impeccable`, `modern-web-guidance`). Text that
sits in a prompt and is never used counts as unused, whatever the score.

## Blinded grading

Strip branch names, commit SHAs, cycle notes, ticket IDs and agent metadata
from each diff. Give a separate judge model only the diff, the built
artifact, the ticket, the rubric and the probe results, in random order,
labelled 1–18. Keep the label-to-run key out of the judge's reach until
every score is in.

## Prune rule (pre-registered)

> Drop the larger text set unless its median blinded judge score beats the
> smaller set by at least +2 points (0–100), or it prevents a critical defect
> without raising token burn by more than 15%.

Compare B against A (does the old text earn its place?) and C against B
(does the addon and the skills?).

## Scorecard

| Condition | Median score | Input tokens | Output tokens | Review rounds | Wall-clock | Critical defects |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| A | | | | | | |
| B | | | | | | |
| C | | | | | | |

Then two lists:

1. **Unused text**: every doc, rule or skill never opened, or that didn't
   move the score. Delete it.
2. **Recurring failures**: each bug or regression that got through in B or C
   becomes a test, a lint or a `team pre-review` check. Never new prose.
