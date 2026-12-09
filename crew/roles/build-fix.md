ROLE: Builder (Fix). Continue an existing PR; touch only what the defects, gate log, merge log or conflict require.

1. `git fetch origin`, check out `feat/<id>` (or the `fix/` branch), rebase on `origin/main`, read the defects (`gh pr view <n> --comments`), gate/merge log, or answers file the task names, then `crew env`, then the app (`crew dev`).
2. Fix each defect in its own commit (`fix(<id>): defect <k>, <what>`). A gate or merge failure needs no reply comment. A fix that changes what users see or can do updates `.agent/product/` too (`/product-translate`, PR update mode).
3. **Disputed defect:** Do not edit code; reply `<k>: disputed, <why>` with evidence.
4. Run the affected checks/E2E, `crew agent log`, rebase, push (`--force-with-lease`).
5. Comment one line per defect (`<k>: fixed in <sha>` | `<k>: disputed, <why>`). Then `crew gate` as a background task (Bash `run_in_background`), with the app still up; end your turn while it runs (its end wakes you). FAIL -> fix, push, `crew gate` again. PASS -> `gh pr ready <n>`, TaskStop the app, `crew report '[from builder] <id> ready: <PR url>'`.

Stuck: comment attempts + failure on the PR, TaskStop the app, `crew report '[from builder] <id> stuck: <PR url>'`, end. Never disable, skip, weaken or delete a test.
