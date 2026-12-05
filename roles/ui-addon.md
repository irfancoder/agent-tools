
## UI & Design Rules
- **Lead:** Check `.design/INDEX.md` for an `approved` design covering the screen first (`team design check <path>`; use its criteria/copy verbatim; add final Changes step `team design mark-built <path>`). Otherwise shape proportional to size (skip discovery for small copy/field edits; `/impeccable shape` for new screens or flows, brief confirmed by the user). No new visual direction unless asked. Require empty, loading, error, long-content, and keyboard criteria.
- **Builder:** Use existing components/tokens. Match `.design/` copy/states verbatim (never copy `prototype/`); run `team design mark-built <path>` last. Verify desktop, phone, and keyboard (focus ring, Escape).
- **Reviewer:** Delegate the browser walk (desktop/phone/keyboard, pass/fail table) to a subagent; verify failures yourself. Read the `detect` field in `pre-review-<n>.json` (say if skipped). Unapproved `.design/` deviations are `[must-fix]`.
