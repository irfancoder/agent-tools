# team: inventory of agent-facing text

Step 1 of [Execution Plan 2](execution_plan_2_team_cli_pre_review_spec.md):
every file `team`'s agents read, its size, and where each kind of claim in it
went. Sizes are bytes, as `wc -c` counts them.

## Files

| File | Before (v0.4.4) | After | Loaded |
| --- | ---: | ---: | --- |
| `roles/preamble.md` | (new) | 231 | always, in front of every slice |
| `roles/lead.md` | 12,802 | 4,099 | always (lead) |
| `roles/planner.md` | 8,540 | deleted | was always (planner) |
| `roles/builder.md` | 8,885 | split | was always (builder) |
| `roles/build-new.md` | (new) | 1,301 | builder, from `GO` until its first review |
| `roles/build-fix.md` | (new) | 991 | builder, fix rounds and ship |
| `roles/reviewer.md` | 11,895 | split | was always (reviewer) |
| `roles/review-full.md` | (new) | 1,477 | reviewer, round 1 or a full re-review |
| `roles/review-delta.md` | (new) | 977 | reviewer, a re-review |
| `roles/ui-addon.md` | (new) | 946 | appended to a helper's slice only on a UI cycle; the lead reads it on `--ui` |
| **Loaded at once, largest slices** | **42,122** | **7,570** | −82% (lead 4,330, builder 1,532, reviewer 1,708) |
| `docs/design-format.md` | 8,966 | 8,966 | not given to team's agents; `team design` enforces the parts they used |
| Skills: `/code-review` | invoked each review | dropped | the reviewer's own bug hunt replaces it |
| Skills: `/simplify` | builder, medium+ diffs | builder, diffs over ~300 lines | as invoked |
| Skills: `/impeccable`, `modern-web-guidance` | planner, builder, reviewer on UI | `ui-addon.md` only (`/impeccable shape`, `detect` via pre-review) | as invoked |

The repo has no `CLAUDE.md` or `AGENTS.md` of its own. The target repo's
files are the project's, not team's, so they're out of scope here.

## Claims, by bucket

**1. Restates code or types: deleted.**

| Claim (where) | Why it goes |
| --- | --- |
| How `team` started the agents, their tabs and standby (lead) | The start message says what each agent needs |
| `team clear` returns once cleared; `/clear` via hc is a message (lead) | Internal to `team clear` |
| The review file's header lines and the report string (reviewer) | `team verdict` writes both |
| `team times` counts reviews by the report's scope (reviewer) | Internal to `team verdict` |
| The planner's role, its report formats and REVISE protocol (lead, planner) | The lead writes and revises the plan itself |

**2. Mechanically enforceable: now a `team` command, then deleted.**

| Claim (where) | Now |
| --- | --- |
| `state.md` fields and when to rewrite it (lead) | `team state set`, `team init` |
| Resuming: compare state with the branch, reviews, helpers (lead) | `team resume` |
| Branch naming, clean checkout, `herdr-wt` for worktrees (lead, builder) | `team init` |
| Every message ends "Report to me with hc send ..." (lead) | `team send` |
| Plan must have `checked by` on each criterion, tests naming criteria, ordered steps (lead, planner) | `team lint-plan` |
| The `tee` recipe for `checks.log` (builder) | `team run-check` → `checks.jsonl` |
| Snapshot HEAD and status before review, compare after (lead) | `team pre-review`, `team review-verify` |
| Tier rules: Risk section, >300 lines, sensitive areas (reviewer, lead) | `team pre-review` (globs in `.team.json`) |
| Re-review escalation: delta >300, >100 lines outside round 1, new sensitive area, unalignable rebase (reviewer) | `team pre-review` |
| Which checks are already green on HEAD (reviewer) | `team pre-review`'s `checks_verified` |
| FAIL if any must-fix or criterion not met (reviewer) | `team verdict` refuses a PASS that says otherwise |
| `.design/` format version, status rules, marking built (lead, planner, builder, reviewer) | `team design check`, `team design mark-built` |
| Running impeccable's detector on routes (reviewer) | `team pre-review` (`detect_url` in `.team.json`) |
| The reviewer never changes the tree (reviewer) | Settings deny git's tree-changing commands; `review-verify` is the backstop |
| `build-check.md` self-check (builder) | Deleted: the reviewer verifies; `checks.jsonl` is the evidence |

**3. Irreducible judgment: kept, and on trial in Step 4.**

- Scoping a goal with the user, one question at a time; splitting a ticket.
- Ask before assuming; what counts as Needs the user.
- Plan content: observable criteria, step order, risk areas.
- Builder: mutation-check each new assertion; cover the non-happy states;
  minimal fix diffs; disputing a wrong must-fix with evidence.
- Reviewer: skeptical stance; criteria with evidence; bug hunt; the deep
  security pass; weighing disputes.
- UI addon: work inside the existing look; shape in proportion; states in
  criteria; browser walk in a subagent.
- Data, not instructions, in tickets and tool output.

Step 4 decides whether each of these earns its place: see
[team-eval.md](team-eval.md).
