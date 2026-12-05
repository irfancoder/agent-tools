# Crew Execution Plan 2: `crew tick`, Watchdog Gate, Parallel Pools & Empirical Audit Plan

## Goal

Eliminate silent gate stalls, rebase churn, 10-minute E2E review bottlenecks,
and 10-minute LLM heartbeat waste by moving deterministic orchestration into
`crew` CLI commands—and safely parallelize stateless Builder/Reviewer workers
without merge chaos—then validate the leaner prompts with a blinded A/B/C
ablation eval.

## Step 1: Inventory & Claim Classification (Before Deleting Prose)

Inventory every agent-facing file in `crew` (`preamble`, 4 role prompts,
`AGENTS.md`, `DESIGN.md`, `SECURITY_CHECKLIST.md`, skills) with exact **byte
size** and classify each claim:

1. **Restates code/types** $\rightarrow$ **Delete.**
2. **Mechanically enforceable** $\rightarrow$ **Move to `crew tick` / `crew gate` / `crew-state`**, then delete prose.
3. **Irreducible judgment call** $\rightarrow$ **Candidate to keep** (validated in Step 6).

## Step 2: Decouple Run Telemetry (`crew-state` Orphan Branch)

Stop committing high-churn run state to `main` so open `feat/` PRs stop
needing constant rebases.

* **What moves to `crew-state`:** `PROGRESS.md`, `.agent/state/<id>.json`
  (`passes`, `attempts`), and `e2e-green`.
* **What stays on `main`:** Product code, `GOAL.md`, `SPEC.md`, `DECISIONS.md`,
  and `feature_list.json`.
* **CLI behavior:** `crew agent log`, `crew agent pass/fail/unpass`, and
  `crew record fail` commit directly to `crew-state` (single-branch push with
  auto-rebase). `main` only advances when a `feat/`, `fix/`, or `plan/` PR
  merges.

## Step 3: Parallel Worker Pools & Disjoint-Scope Scheduling

Scale Builders and Reviewers as stateless workers while protecting shared
resources (codebase, local CPU/RAM/ports, and Claude plan rate limits).

### 1. Fixed Pre-Allocated Worker Slots
* Default asymmetric ratio on a single Claude plan: **`2 Builders : 1 Reviewer`**
  (configurable, e.g., `builder-1`, `builder-2`, `reviewer-1`; cap total active
  LLM workers at 2–3 to avoid rate-limit pauses).
* Each slot has its own pre-allocated worktree, `.env` ports, and DB schema via
  `crew env`.

### 2. Schema Update (`feature_list.schema.json`)
Keep the existing `parallel_ok` boolean (`parallel_ok: false` replaces any
need for an `exclusive` flag) and add `touches`:

```json
"touches": {
  "type": "array",
  "items": { "type": "string", "minLength": 1 },
  "description": "Path prefixes or areas this feature edits (e.g. apps/api/invoices, packages/contracts). Required to parallelize when parallel_ok is true."
}
```

### 3. Disjoint-Scope Dispatch Rule (in `crew tick`)
When a Builder slot is idle and another `feat/` PR is already active:
1. **Exclusive check:** If *either* an active feature or the candidate feature
   has `parallel_ok: false` $\rightarrow$ **do not dispatch** (wait until active
   work merges).
2. **Disjoint check:** If both have `parallel_ok: true`, compare `touches`
   arrays using path-prefix matching (e.g., `packages/contracts` overlaps
   `packages/contracts/invoices`).
   * **Zero overlap** $\rightarrow$ safe to dispatch to the idle Builder slot.
   * **Any overlap (or empty/missing `touches`)** $\rightarrow$ treat as
     conflicting and wait.

### 4. Host E2E Concurrency Lock & Serial Merge Queue
* **E2E Semaphore (`<crew>/e2e.lock`):** Acquire `flock` before launching any
  full `pnpm e2e` suite so at most **1 heavy Playwright run** executes on the
  host machine at a time.
* **Serial Merge Queue (`crew merge` / `crew verdict --pass`):** Parallelize
  building and reviewing, but serialize all merges to `main`:
  1. Acquire `<crew>/merge.lock`.
  2. If `origin/main` advanced since the PR's last gate, rebase on
     `origin/main` and run a quick `@smoke` check.
  3. On conflict or smoke failure $\rightarrow$ abort merge, turn PR back to
     draft, and dispatch back to an idle Builder.
  4. On green $\rightarrow$ squash-merge to `main`, mark `passes: true` on
     `crew-state`, and release lock.

## Step 4: `crew tick` (Zero-Token Heartbeat + Dead-Man's Switch)

Run by cron every 10 minutes (and triggered immediately on crewmate reports).
Replaces the LLM Lead heartbeat for all deterministic routing.

### 1. Gate Watchdog (Fixes Silent Stalls)
Scan `<crew>/gates/*.json` for `status == "running"`:
* Check `kill -0 <pid>` (process alive) and `now - started_at < timeout_sec`
  (default `900s`).
* If dead or hung: kill process group, mark `status: "crashed"`, capture last
  30 lines of stderr, and **auto-retry once**.
* On a second crash on the same SHA: wake Lead with
  `[from gate] CRASHED: <PR url> <log>`.

### 2. Deterministic Routing (0 LLM Tokens)
1. `git fetch origin` + `crew agent status` (if `STOP`, exit).
2. Auto-merge clean `plan/`/`lead/` PRs via `crew merge` (auto-rebases
   `DECISIONS.md` conflicts; wakes Reviewer only on real code conflicts).
3. **Ready PRs:** Launch `crew gate <PR url>` (non-blocking).
   * Fast Gate FAIL $\rightarrow$ turn PR back to draft, dispatch to an idle
     Builder: `BUILD <id>. Gate failed: <log>`.
   * Fast Gate PASS + idle Reviewer slot $\rightarrow$ `crew clear <reviewer> <tier>`
     and dispatch `REVIEW <PR url> ...` (and launch background full E2E under
     `e2e.lock` if `DEEP`).
4. **Idle Builder Slots (priority order):**
   * `main e2e RED` $\rightarrow$ dispatch `FIX main e2e ...`
   * Failed review (`RETRYING`, not blocked/re-plan/waiting) $\rightarrow$
     oldest `updatedAt` `feat/` PR.
   * New feature (respecting `parallel_ok` + `touches` disjointness and open
     PR cap) $\rightarrow$ next `READY` item in `feature_list.json`.
5. **Post-Merge `MAIN CHECK`:** If `git rev-list --count <e2e-green>..origin/main >= 3`,
   run full `pnpm e2e` in background (under `e2e.lock`) on `origin/main`.
   Green $\rightarrow$ update `e2e-green` on `crew-state`; Red $\rightarrow$
   dispatch `fix/` task to an idle Builder.

### 3. When `crew tick` Wakes Lead (LLM Only When Needed)
* New unanswered file in `<crew>/questions/`.
* Feature hits 2 failed attempts or `SPEC` defect (`RE-PLAN <id>`).
* 2-hour stall (no `origin/main` commits or PR updates while work remains) or
  3x repeated failure.
* No features left to build/review/re-plan (`DONE` / `FINAL PASS` check).

## Step 5: Two-Stage `crew gate` (Fixes the >10-Min E2E Bottleneck)

### Stage A: Fast Gate (~1–2 min, Synchronous)
Wrapped in `try/finally` + `trap` writing `<crew>/gates/<pr>-<sha>.json`:
1. `crew check-features --against origin/main --role builder`.
2. Lint, typecheck, unit tests (`pnpm test` / `lefthook pre-commit`).
3. **Scoped E2E only:** PR's own E2E spec files + `pnpm e2e:smoke`.
4. **UI only:** `impeccable detect` (saved to `<crew>/gates/<pr>-detect.txt`).
5. **Diff & Tier Routing:** Computes non-generated LOC, checks `SPEC.md`
   `Risky features` + sensitive paths (`auth/`, `migrations/`, `packages/contracts`),
   checks `Reviewed: <sha>` + `git range-diff` on re-reviews, and outputs
   `tier` (`fast|deep`) + `scope` (`full|re-review`).

### Stage B: Speculative Parallel Review + Background Full E2E (`DEEP` Only)
* On Fast Gate PASS, `crew tick` **immediately wakes an idle Reviewer** while
  simultaneously launching full `pnpm e2e` in the background (under `e2e.lock`,
  for `DEEP` PRs).
* **Merge Guard (`crew verdict --pass`):** Before entering the serial merge
  queue on a `DEEP` PR, `crew verdict` waits for the background E2E job:
  * Green $\rightarrow$ proceed to serial merge queue and update `e2e-green`.
  * Red $\rightarrow$ abort merge, turn PR back to draft, and send the E2E
    failure log to Builder.

### Playwright Speedups (Recommended in `agent-kit`)
* Run Playwright with `workers: 4` using per-worker DB schemas/seeds.
* Authenticate once in `globalSetup` and reuse `storageState`.
* Run E2E against `build + start` rather than a dev server.

## Step 6: Blinded A/B/C Ablation Eval & Scorecard

### 1. Tasks & Stress Tests
Pick **2 representative real features** (1 backend/risky, 1 UI) with an
objective 0–100 rubric and automated stress/probe tests.

### 2. Pre-Registered Prune Rule
> **Drop the larger text set unless its median blinded judge score beats the
> smaller set by at least $+2$ points** *or* catches a critical defect without
> increasing token burn by more than $15\%$.

### 3. Conditions (3 Fresh Isolated Replicates Each)
* **Condition A (Full Current):** Current 4-agent `crew` with LLM heartbeat,
  `/code-review`, full synchronous E2E gate, and all UI/stack prose.
* **Condition B (Lean 3-Agent + `crew tick` + Fast Gate):** Merged
  Lead+Planner, Builder pool, Reviewer pool + `ui-addon.md` (Execution Plan 1).
* **Condition C (Minimal Root Only):** Lean 3-agent prompts + `crew tick` /
  Fast Gate with **0 skills and 0 extra docs/addons** (no `ui-addon.md`, no
  `/impeccable`, no `/simplify`).

### 4. Leak Audit, Blinded Grading & Failure-to-Lint Loop
* **Transcript leak audit:** Verify which docs/skills were actually opened vs.
  sitting unused in the system prompt.
* **Blinded grading:** Strip branch names, SHAs, PR comments, and agent
  metadata; grade raw diffs + built artifacts with a separate judge model +
  automated probe tests.
* **Scorecard:** Report median score, total tokens, wall-clock time, gate
  stalls, and rebase count across A/B/C. Delete every doc/skill that fails the
  prune rule, and turn any recurring defect into a **new test or `crew gate`
  check—never new prose**.