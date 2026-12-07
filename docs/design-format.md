# The `.design/` format (v2)

A design that has been settled before any code is written, kept in the repo
where anyone building the UI can find it. `reka` writes it. It's meant to be
read by:

- an engineer, on their own or pair-prompting with any coding agent (Claude
  Code, Cursor, Codex);
- `team`, whose lead takes a design as a ticket.

So the format makes sense without any tooling. Nothing in it refers to `hc`,
cycle folders or agent roles.

A design says **what** to build: screens, states, copy, the components and
tokens to use, and how to check the result. It doesn't say **how**: which
files to change and in what order is for whoever builds it.

`reka`'s `direction` mode, which sets the app's overall look, doesn't use this
format. It writes `DESIGN.md`, and leaves the token files to whoever builds
the look.

## Layout

```
.design/
  INDEX.md                         one row per design
  <design-id>/                     kebab-case, e.g. csv-export
    design.md                      the handoff: frontmatter, then the body below
    ux-plan.md                     the agreed UX plan: flows, IA, states, copy
    prototype/index.html           the chosen design, every screen and state
```

There are no images. The prototype is the visual reference: a coding agent
reads its markup more exactly than a picture, and anyone can render any state
from it. Screenshots for review go in the pull request (`reka` publishes them
to a `reka-shots` branch, so they never reach the default branch).

`.design/` is committed. A design arrives through a `design/<design-id>` pull
request, so it's reviewed like code.

## `INDEX.md`

A table with one row per design, newest first:

```markdown
| id | status | covers | title |
| --- | --- | --- | --- |
| csv-export | approved | /transactions, Export dialog | Export transactions as CSV |
```

Keep it in step with each `design.md`'s frontmatter. Where they disagree, the
frontmatter wins.

## `design.md` frontmatter

```yaml
---
format: 2
id: csv-export
title: Export transactions as CSV
status: approved
covers: [/transactions, Export dialog]
refs: [MYB-2471, "#34"]
base: 3f2a1c9
superseded_by: -
---
```

| Field | Required | Meaning |
| --- | --- | --- |
| `format` | yes | The format version. This document is version `2`. |
| `id` | yes | Same as the folder name. |
| `title` | yes | What the design is, in a few words. |
| `status` | yes | `draft`, `approved`, `built` or `superseded`. |
| `covers` | yes | The routes (`/settings/export`) or screen names (`Export dialog`) the design applies to. This is the main way a design is found. |
| `refs` | no | Ticket IDs from any tracker: Linear, GitHub issues, anything. |
| `base` | yes | The commit the design was made against. |
| `superseded_by` | yes | The id of the design that replaced this one, or `-`. |

### Status

- `draft`: still being worked on. Don't build from it.
- `approved`: agreed, and ready to build. **Readers trust only this status.**
- `built`: shipped. The pull request that ships a design sets this.
- `superseded`: replaced by the design named in `superseded_by`.

Each route or screen name is covered by at most one `approved` design.

## `design.md` body

These sections, in this order:

1. **How to use this design.** Always this paragraph, word for word:
   > Build what this design specifies. Don't redesign it. If the code makes
   > something here impossible or wrong, stop and ask rather than deviating.
2. **Summary.** What the design is for and who it's for, in two or three
   sentences.
3. **Screens.** For each screen: its route or screen name, a link to it in
   the prototype (`prototype/index.html?screen=<screen>&state=default`), its
   layout in words, and the existing components and tokens it uses. Any
   place it deliberately departs from them is said here.
4. **States.** Empty, loading, error, long content, no permission, and any
   others that apply. Each has an exact description and, where the
   prototype shows it, a link to it (`?screen=<screen>&state=<state>`).
5. **Copy.** Every user-facing string, exactly as it should appear.
6. **Interactions.** Keyboard use, focus, transitions, and how the screen
   behaves at different sizes.
7. **Acceptance criteria.** A numbered checklist that someone can check by
   looking at the running app.
8. **Out of scope.**
9. **Open questions.** Empty once the status is `approved`.

## Rules

**Finding a design.** Before UI work, look in `.design/INDEX.md` for an
`approved` design whose `covers` includes the route or screen you're changing,
or whose `refs` includes your ticket's ID.

**Getting agents to look.** The first `reka` pull request in a repo adds this
line to its `AGENTS.md` (or `CLAUDE.md`, if that's what the repo uses):

> Before UI work, check `.design/INDEX.md` for an approved design covering
> that screen.

**Building from it.** Follow the design. If the code has moved on since `base`
in a way the design depends on, or something in it can't be built as
written, ask the design's owner. Don't quietly deviate. When your pull request
ships the design, set its `status` to `built`, in both `design.md` and
`INDEX.md`.

**The prototype.** `prototype/index.html` is one standalone HTML file that
imports nothing from the app, so lint, typecheck and the build never pick it
up. It opens from disk, at desktop and phone width. So that it can be read as
well as looked at:

- Every state is static markup in the file, one
  `<section data-screen="<screen>" data-state="<state>">` each, named as in
  `design.md`. Script only shows one at a time, chosen by
  `?screen=<screen>&state=<state>` or a small state switcher.
- An element that stands for one of the app's components carries its name
  and props as the app knows them: `data-component="Button"
  data-variant="secondary"`. A component the app doesn't have yet is
  `data-component="new:<Name>"`, and `design.md` describes it.
- Tokens are CSS custom properties under the app's own token names, with the
  app's values.
- Its text is the Copy section's, exactly.
- Behaviour it only fakes (routing, permissions, URL state) is specified in
  Interactions, not in its script.

Build from `design.md` and the prototype's markup: the components, props,
tokens and copy it names. To compare your build, open the same state in the
prototype at the same width. Don't copy the prototype's code into the app.

**Format 1.** Designs written before format 2 have `format: 1`. They have a
screenshot per state in `screens/<screen>-<state>.png`, linked from Screens
and States, and the prototype is optional and only a reference. A reader that
knows format 2 reads format 1 too: build from `design.md` and the
screenshots.

**Changing the format.** A change that existing readers would misread raises
`format`. A reader that finds a `format` it doesn't know stops and says so.

## Example

`.design/INDEX.md`:

```markdown
| id | status | covers | title |
| --- | --- | --- | --- |
| csv-export | approved | /transactions, Export dialog | Export transactions as CSV |
```

`.design/csv-export/design.md`:

````markdown
---
format: 2
id: csv-export
title: Export transactions as CSV
status: approved
covers: [/transactions, Export dialog]
refs: [MYB-2471]
base: 3f2a1c9
superseded_by: -
---

# Export transactions as CSV

## How to use this design

Build what this design specifies. Don't redesign it. If the code makes
something here impossible or wrong, stop and ask rather than deviating.

## Summary

Finance staff export the transactions they're looking at to reconcile them in
a spreadsheet. The export takes the current filters, so what they download is
what they see.

## Screens

### /transactions

[In the prototype](prototype/index.html?screen=transactions&state=default)

The existing transactions page, unchanged except for an **Export** button at
the right end of the filter bar, after the date range. It uses the existing
`Button` in its `secondary` variant with the `download` icon.

### Export dialog

[In the prototype](prototype/index.html?screen=export-dialog&state=default)

A `Dialog` (existing component), 480px wide on desktop and full width on
phones. From top to bottom: the title, a one-line summary of what will be
exported, a `RadioGroup` to choose which columns, and the actions,
right-aligned.

## States

- **Default:** the summary shows the row count and the filters in use.
  [prototype](prototype/index.html?screen=export-dialog&state=default)
- **No rows:** the Export button on the page is disabled, with a tooltip.
  [prototype](prototype/index.html?screen=transactions&state=empty)
- **Preparing:** the primary button shows a spinner and the dialog can't be
  closed. [prototype](prototype/index.html?screen=export-dialog&state=preparing)
- **Over 50,000 rows:** an inline `Alert` (warning) above the actions; the
  export still runs.
  [prototype](prototype/index.html?screen=export-dialog&state=large)
- **Failed:** an inline `Alert` (error) replaces the summary; the primary
  button reads "Try again".
  [prototype](prototype/index.html?screen=export-dialog&state=error)
- **No permission:** people without the `export` permission don't see the
  Export button.

## Copy

| Where | Text |
| --- | --- |
| Page button | Export |
| Disabled tooltip | Nothing to export with these filters |
| Dialog title | Export transactions |
| Summary | {count} transactions, {filters} |
| Column choice | Columns shown on screen / All columns |
| Large warning | This is a large export and may take a minute. |
| Error | The export didn't finish. Your filters are kept, so you can try again. |
| Primary action | Download CSV |
| Primary action, after an error | Try again |
| Secondary action | Cancel |

## Interactions

- The Export button is reachable by Tab after the date range; Enter or Space
  opens the dialog.
- The dialog traps focus, starts on the first radio option, and Escape closes
  it (except while preparing). Closing it returns focus to the Export button.
- When the download starts, the dialog closes.
- Below 640px the actions stack, primary on top.

## Acceptance criteria

1. The Export button appears at the right end of the filter bar on
   /transactions.
2. With filters that match no rows, the button is disabled and shows the
   tooltip.
3. The dialog's summary shows the row count and the active filters.
4. "Download CSV" downloads a file whose rows match the table's filters, and
   whose columns follow the choice made.
5. Over 50,000 rows, the warning shows and the export still completes.
6. If the export fails, the error shows and "Try again" retries it.
7. Without the `export` permission, the button isn't shown.
8. The whole flow works by keyboard alone, and focus returns to the Export
   button when the dialog closes.

## Out of scope

- Formats other than CSV.
- Scheduled or emailed exports.

## Open questions

None.
````
