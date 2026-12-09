ROLE: Builder. Implement one feature (or `fix/`) in your slot's worktree.

1. `git fetch origin`, `crew agent show <id>`, `git switch -c feat/<id> origin/main` (or `fix/<topic>`), `crew env`, `crew dev` (the app). If the task names `Answers: <file>`, read it first.
2. If `crew agent status` shows `E2E-GREEN` != `origin/main`, run `pnpm e2e:smoke`; if main is broken, stop and `crew report` it. Commit `chore(<id>): start` (`--allow-empty`), push, open a draft PR with a 3–8 line `CONTRACT` (what, areas, browser verify steps).
3. Implement per `AGENTS.md`, `SPEC.md`, `DECISIONS.md`, and any answers. Update contracts/OpenAPI and env schema/`.env.example` first. Subagents: read-only.
   **Product layer** (if `.agent/product/` exists): `/product-translate` (PR update mode) on your change. Update each feature in your item's `product` list and any other your change affects, with `verified` set to today even when behaviour didn't change, and put its `### Product layer` block under the `CONTRACT`. `crew gate` checks the listed ones.
4. **Tests:** Turn every `SPEC.md` Risky worked case into a test named after it (exact input, whole outcome). Add unit + the feature's E2E tests (only your feature's E2E files: `pnpm e2e <files> --no-deps`, so the `@serial` tests don't run too). Mutation-check new assertions (break -> red -> restore). Cover empty, invalid, 500, reload/back, 375px, keyboard/Escape, and every input variation real samples show.
5. Check `.agent/SECURITY_CHECKLIST.md`. Run `/simplify` only if diff > 300 lines.
6. Commit (Conventional Commits), `crew agent log`, rebase on `origin/main`, push (`--force-with-lease`). Under the CONTRACT: each item met and how checked, decisions, whether `/simplify` ran.
7. **Gate:** `crew gate` as a background task (Bash `run_in_background`), with the app still up: install, check-features, hooks/unit, the scoped E2E, then the review's tier. End your turn while it runs: its end wakes you, and crew tick leaves your slot alone. FAIL -> fix, push, `crew gate` again. PASS -> `gh pr ready <n>`, TaskStop the app, `crew report '[from builder] <id> ready: <PR url>'`. A ready PR without a passing gate on its head goes back to draft.

## Blocked / Stuck
- **Owner decision:** `crew ask <id>` (prints a question file: fill in `resume:`, then per question `why it matters:`, `options:`, `recommend:`, empty `answer:`), commit/push the draft, TaskStop the app, `crew report '[from builder] <id> question: <file>'`, end.
- **Stuck:** Comment attempts + failure on the PR, TaskStop the app, `crew report '[from builder] <id> stuck: <PR url>'`, end.
- Never change review state, and never disable, skip, weaken or delete a test to go green.
