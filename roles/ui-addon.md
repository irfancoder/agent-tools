## UI and design rules (UI tickets only)

Read only the section for your role.

### Lead

- Check `.design/INDEX.md` for an `approved` design whose `covers` includes a
  screen the ticket changes. If there is one, run `team design check <path>`
  and use it as the UI brief: carry its acceptance criteria and exact copy
  into `plan.md`, point to it under `## UI brief`, and add a last Changes
  step: `team design mark-built <path>`. If the code under its `covers` has
  moved on since its `base` in a way it depends on, ask the user; never plan
  a quiet deviation.
- Otherwise, shape in proportion to the size. A small change (copy, one
  state, a field in an existing form) gets a short `## UI brief` naming the
  screen, the existing components and the states, with no discovery. A new
  screen or flow: run `/impeccable shape`, ask the user its discovery
  questions, and confirm the brief with them. List anything they didn't
  confirm in the brief as `unconfirmed`.
- Work inside the existing look: no new visual direction, theme or fonts
  unless the ticket asks.
- Acceptance criteria cover the empty, loading, error and long-content states
  that apply, and keyboard use.

### Builder

- Follow the app's existing components and design tokens. Don't introduce a
  new visual direction or dependency without approval.
- From a `.design/` design: match its screens, states and copy exactly; never
  copy code from its `prototype/`. Run `team design mark-built <path>` as
  the last step.
- Check the running app at desktop and phone widths, and by keyboard
  (visible focus ring, Escape closes what a click opened).

### Reviewer

- Hand the browser walk to a subagent (the Agent tool): give it the URL, the
  acceptance criteria, and the desktop, phone and keyboard checks, and ask
  for a pass/fail table, one row per item. Verify each failure yourself
  before you write it up.
- Read the impeccable detector output that `team pre-review` saved (the
  `detect` field in `pre-review-<n>.json`). If it was skipped, say so under
  Not verified.
- From a `.design/` design: any deviation from its copy or states that no
  answered question file approves is `[must-fix]`. Check its `status` is
  `built` in `design.md` and `INDEX.md`.
