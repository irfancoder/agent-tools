# Execution Plan 2: `team` CLI, Pre-Review Spec & Empirical Audit Plan

## Goal

Move all deterministic state-machine logic, git math, log parsing, and protocol
formatting out of LLM system prompts into `team` CLI subcommands, then prove
empirically—via a blinded A/B/C ablation eval—which remaining prose actually
earns its context window.

---

## Step 1: Inventory & Claim Classification (Before Deleting Anything)

Audit every agent-facing file in the repo (`AGENTS.md`, `CLAUDE.md`, `team`
system prompts, skills, `.design/` docs, and rules). Produce an inventory table
with exact **byte size** and classify every claim into one of three buckets:

1. **Restates code or types** $\rightarrow$ **Delete immediately.**
2. **Mechanically enforceable** $\rightarrow$ **Convert into `team` CLI, CI, lint,
   or test, then delete the prose** (see Sections 2 & 3 below).
3. **Irreducible judgment call** $\rightarrow$ **Candidate to keep** (only if
   concise and survives the blinded ablation eval in Section 4).

---

## Step 2: `team pre-review <cycle>` (Stage A — 0 LLM Tokens)

Run by Lead immediately after Builder reports ready, **before** waking Reviewer.

### Inputs
* `<cycle>` directory containing `state.md`, `plan.md`, `checks.jsonl`, and
  previous `review-*.md` files (if any).

### Deterministic Checks (Fail Fast $\rightarrow$ Bounce to Builder)
1. **Worktree Snapshot:**
   * Capture `HEAD=$(git rev-parse HEAD)` and `git status --porcelain`.
   * If working tree is dirty, exit `1` with: `FAIL: uncommitted changes in work folder`.
   * Save `snapshot_sha` to `state.md`.
2. **Checks Verification (`checks.jsonl`):**
   * Read `<cycle>/checks.jsonl`.
   * Verify at least one green (`exit: 0`) check entry exists for the current
     `HEAD` SHA.
   * If missing or any required check exited non-zero, exit `1` with the
     failing command and tail of output.
3. **UI Static Detector (only if `ui: true` in `state.md`):**
   * Run `~/.claude/skills/impeccable/scripts/impeccable detect` (if dev server
     or target route is configured) and save output to `<cycle>/detect-<n>.txt`.

### Diff Analysis & Routing (`diff-stats`)
Compute stats against `base` (Round 1) or `previous` (Rounds 2–3):

1. **Rebase Detection (Rounds 2–3):**
   * Run `git merge-base --is-ancestor <previous> HEAD`.
   * If false, flag `rebased: true` and provide `git range-diff <base>..<previous> <base>..HEAD`.
2. **Non-Generated LOC Count:**
   * Run `git diff --numstat <ref>...HEAD` excluding lockfiles and generated
     files (`*.lock`, `package-lock.json`, `pnpm-lock.yaml`, `*.generated.*`,
     `dist/`, `*.min.*`).
3. **Tier Selection (`FAST` vs `DEEP`):**
   * Force `DEEP` if **any** of the following match:
     * `plan.md` has a non-empty `## Risk` section.
     * Prior round was `DEEP`.
     * Non-generated LOC $> 300$.
     * Diff touches sensitive path globs (configurable in `.team.json`, default:
       `**/auth/**`, `**/permissions/**`, `**/billing/**`, `**/migrations/**`,
       `**/schema.*`).
   * Otherwise `FAST`.
4. **Scope Selection (`full` vs `re-review`):**
   * Round 1 $\rightarrow$ `full`.
   * Rounds 2–3 $\rightarrow$ `re-review`, **escalated to `full`** if:
     * Delta LOC $> 300$ or touches a new sensitive path not in Round 1.
     * Delta adds $> 100$ lines outside Round 1's touched files.
     * `rebased: true` and `range-diff` cannot cleanly align.

### Output (stdout JSON / concise text for Lead)
```json
{
  "status": "ready",
  "round": 2,
  "tier": "fast",
  "scope": "re-review",
  "base": "a1b2c3d",
  "previous": "e4f5g6h",
  "head": "i7j8k9l",
  "loc_changed": 42,
  "checks_verified": ["pnpm typecheck", "pnpm test src/export"],
  "rebased": false
}
```

---

## Step 3: Supporting `team` Subcommands (Prune & Enforce)

Move all enforceable rules into these CLI commands and CI/tests **first**, then
delete the corresponding prose from the prompts:

| Command | Replaces in Prose | Behavior |
| :--- | :--- | :--- |
| `team init <ID> [--ui]` | Lead folder/worktree setup | Creates `<cycle>/`, saves `ticket.md`, initializes `state.md`, creates worktree via `herdr-wt` if in worktree mode. |
| `team state set <step>` | Lead manual YAML rewrites | Atomically updates `step`, `round`, `waiting_on`, and UTC `updated` timestamp in `<cycle>/state.md`. |
| `team resume` | Lead startup reconciliation | Scans open cycles, compares `state.md` against `git HEAD`, `review-*.md`, and `hc ls`, auto-fixes drift, prints concise status. |
| `team send <helper> "<msg>"` | Manual `hc send` footer rule | Wraps `hc send` and auto-appends `Report to me with hc send $HC_TERMINAL_ID when done or stuck.` |
| `team lint-plan <file>` | Lead manually checking `plan.md` | Verifies required headings, every acceptance criterion has `checked by:`, and tests reference criterion numbers. Exits non-zero with exact missing items. |
| `team run-check <cycle> -- <cmd>` | Builder bash `tee` wrapper | Runs `<cmd>`, prints output, and appends `{"sha","cmd","exit","ts","tail"}` to `<cycle>/checks.jsonl`. |
| `team review-verify <cycle>` | Lead post-review tree check | Compares current `git rev-parse HEAD` and `git status --porcelain` against `state.md` snapshot. Exits `1` if Reviewer dirtied the tree. |
| `team verdict <cycle> --pass\|--fail --scope <s> [--spec]` | Reviewer string-format coupling | Validates `review-<n>.md` (blocks `--pass` if `[must-fix]` exists), updates `team times` metrics, and sends the exact formatted report to Lead. |
| `team design check <path>` / `mark-built <path>` | `.design/` frontmatter rules across 4 prompts | Validates `format: 1` and `status: approved`; updates `status: built` in both `design.md` and `INDEX.md`. |

*Also enforce Reviewer read-only permissions at the harness/tool level rather
than relying on prompt instructions.*

---

## Step 4: Blinded A/B/C Ablation Eval & Scorecard

Before keeping any remaining instructions, skills (`/simplify`, `/code-review`,
`/impeccable`, `modern-web-guidance`), or addons, run an empirical eval.

### 1. Tasks & Stress Tests
Pick **2 representative real tickets** from the repo (1 backend/logic, 1 UI),
each with an objective scoring rubric and automated stress/probe tests.

### 2. Pre-Registered Prune Rule
Define before running:
> **Drop the larger text set unless its median blinded judge score beats the
> smaller set by at least $+2$ points** (on a 0–100 rubric) *or* prevents a
> critical defect without increasing token burn by more than $15\%$.

### 3. Conditions (3 Fresh Isolated Replicates Each)
Run on clean commits that differ **only** in the agent-facing text under test:
* **Condition A (Full Current):** Current 4-agent setup with all skills,
  `build-check.md`, `/code-review`, and UI docs.
* **Condition B (Lean 3-Agent + Domain Addons):** Merged Lead+Planner, Builder,
  Reviewer + `team pre-review` + lazy-loaded `ui-addon.md` (Execution Plan 1).
* **Condition C (Minimal Root Only):** Lean 3-agent prompts + `team pre-review`
  with **0 skills and 0 extra docs/addons** (e.g., no `ui-addon.md`, no
  `/impeccable`, no `/simplify`).

### 4. Transcript Leak Audit & Blinded Grading
* **Leak audit:** Inspect every run's transcript to verify which docs/skills
  were **actually opened/used** vs. sitting unused in the system prompt.
* **Blinded grading:** Strip branch names, commit SHAs, cycle notes, and
  agent metadata. Pass **only the raw diffs + built artifacts** to a separate
  judge model alongside automated probe tests.

### 5. Scorecard & Failure-to-Lint Loop
Produce a final report containing:
1. **Scorecard:** Median rubric score, total input/output tokens, review
   rounds, and wall-clock time across Conditions A, B, and C.
2. **Unused text:** Every doc, rule, or skill that was never opened or failed
   to move the score $\rightarrow$ **delete it**.
3. **Recurring failure modes:** Any bug or regression that slipped through in
   Condition B or C gets converted into a **new test, linter, or `team pre-review`
   check—never new prose**.