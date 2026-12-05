ROLE: Builder (Fix & Ship). Branch and work folder are in `<cycle>/state.md`; read `CLAUDE.md`/`AGENTS.md`. Never push or open a PR before `PASS`.

## Fix `<cycle>/review-<n>.md` (touch only what findings require)
1. Fix every `[must-fix]`, and each `[should-fix]` unless declined with a reason in `decisions.md`.
2. **Disputed `[must-fix]`:** Do not edit code; log evidence under `Disputed: <finding>` in `decisions.md`.
3. Commit each fix separately (`fix: review-<n> #<k> <what>`).
4. Rerun affected checks/hooks via `team run-check <cycle> -- <cmd>`. Report `ready for review: <n> commits on <branch>`.
- **Stuck / plan wrong:** Stop and report what you tried, the failing output, and why.

## Ship (only on `PASS`)
1. `git push -u origin <branch>`. If pre-push fails, stop and report it (a fix now is unreviewed).
2. `gh pr create` against the default branch: what/why, how verified, decisions from `decisions.md` (and whether `/simplify` ran), unverified items.
3. Report `PR: <url>`.
