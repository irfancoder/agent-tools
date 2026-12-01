# agent-tools

Claude Code agent teams that run as terminals in the [Herdr](https://herdr.dev) app, so you can watch every agent there.

- **`team`** opens four Claude Code agents for a repo: a **lead** you give the work to, and its **planner**, **builder** and **reviewer**. You paste a ticket into the lead, or tell it what you want, or point it at an approved design in the repo's [`.design/`](docs/design-format.md) folder, which it takes as the ticket. It asks one question at a time, shows you the ticket it will work from, and takes it to an open pull request. It works on any git repo with a GitHub remote, using whatever checks the repo's `CLAUDE.md` or `AGENTS.md` names. Only the lead asks you anything: when a helper needs your input (the planner shaping a UI, say), its questions come to you through the lead.
- **`herdr-wt`** makes a worktree in `~/.herdr/worktrees/<repo>/<branch-slug>` and opens it as a space in the app. `team` uses it.
- **`crew`** is a self-driving team for repos in [agent-kit](https://github.com/irfancoder/agent-kit)'s layout. See `crew help`. Only its lead asks you anything. Once the goal is agreed, a question that only you can answer also arrives as a `needs-decision` issue; the feature waits for your answer, in the lead's terminal or on the issue, while the crew carries on with the rest.

- **`reka`** settles a UI design before anyone codes it. You agree a UX plan with **ux**, the UX specialist, then pick a concept on [impeccable](https://impeccable.style)'s decision page. ux turns the concept you lock into a clickable prototype of every screen and state, and once you approve it, writes it up and opens a `design/<id>` pull request. It's one agent, and it never touches the app's code.

**Designs.** [`.design/`](docs/design-format.md) is the format `reka` writes: a UI design's screens, states, copy and checks, kept in the repo for an engineer, any coding agent or `team`'s lead to build from.

## Install

On a Mac with Homebrew (each brings `herdr-wt` with it):

```bash
brew install irfancoder/tools/team
```

```bash
brew install irfancoder/tools/crew
```

`reka` isn't in the Homebrew tap yet; install it with Nix.

With Nix, any of them:

```bash
nix profile add github:irfancoder/agent-tools#team
```

## Before the first run

1. Install the Herdr app and add this machine in it. That installs herdr-core (`hc`).
2. Install [Claude Code](https://claude.com/claude-code) and sign in.
3. Sign in to GitHub so the builder can push and open PRs: `gh auth login`, then `gh auth setup-git`. Set `git config --global user.name` and `user.email` too.
4. Trust `~/.herdr/worktrees` in Claude once: `mkdir -p ~/.herdr/worktrees && cd ~/.herdr/worktrees && claude`, accept, and exit. A repo gets Claude's trust question once, the first time an agent starts in it. Answer it in the app.

## Using team

In a terminal in the Herdr app, `cd` into the repo and run `team start`. The lead gets a tab of its own, and the helpers sit side by side in a second tab. The terminals are named `team-<repo>-lead`, `-planner`, `-builder` and `-reviewer`, so each repo can have a team of its own at the same time; `hc kill team-<repo>-lead` ends all four.

- **`--mode branch`** (default): each ticket gets a branch in the repo's own checkout, which must be clean and which you can't use meanwhile.
- **`--mode worktree`**: each ticket gets its own worktree, opened as its own space in the app. Your checkout is left alone.

Branches are named `<your GitHub login>/<ticket>-<slug>`. Each ticket's handoff files (ticket, plan, reviews, summary and the lead's `state.md`) go in `.agent-cycles/`, which is never committed. A new lead finds an unfinished cycle there and offers to carry on with it.

**Models.** The builder runs Sonnet; the lead, planner and reviewer run Opus. To change that, add lines like `builder opus` to `~/.config/agent-tools/models`, or pass `--model builder=opus` to one start.

**Timings.** Each agent records when it gets a message and when it finishes a turn, in `~/.local/state/agent-tools/<repo>/timings.jsonl` on your machine, never in the repo. `team times` (or `crew times <repo>`) shows how long each role spends per kind of task, how busy each is, how long a finished build waits for review and a failed review waits for its fix, and each ticket from first task to last. Waits and tickets leave out `crew pause` time.

## Using reka

In a terminal in the Herdr app, `cd` into the repo and run `reka start`. ux gets a tab of its own, in a terminal named `reka-<repo>-ux`: one reka per repo, and it can run alongside a `team` on the same repo. `hc kill reka-<repo>-ux` ends it. It needs the [impeccable](https://impeccable.style) skill in `~/.claude/skills/impeccable`, at the version reka was tested with (`reka/IMPECCABLE_VERSION`). `reka impeccable` shows the installed and tested versions; `reka impeccable use tested` (or `latest`, or a version number) installs one, with the machine's `npx`. `reka start` warns when they differ, but never installs on its own. Tell ux what you want designed, in one of two modes:

- **feature**: a design inside the app's existing look. The handoff is `.design/<id>/`, prototype included, which `team`'s lead takes as a ticket.
- **direction**: the app's overall look. The handoff is `DESIGN.md`; the token files are left for whoever builds it.

How it goes: ux asks about the problem and shows you a UX plan to approve. It then runs impeccable's concept round in a `design/<id>` worktree: you compare concepts on impeccable's decision page, steer or re-roll, and lock one. ux builds the locked concept as one standalone `index.html` (the repo's tokens copied in, every state behind a switcher, no dev server, no app code), screenshots it against the plan, and asks you to approve it before writing the handoff. The pull request shows the approved screens in its description, desktop and, where the layout changes, phone.

Each design's session files (brief, UX plan, the prototype, screenshots and ux's `state.md`) go in `~/.herdr/worktrees/<repo>/.reka/<id>/`, never in the repo. A new ux finds an unfinished session there and offers to carry on with it.

ux runs Opus. Change it as for `team` (`ux sonnet` in `~/.config/agent-tools/models`, or `--model ux=sonnet`). `reka times` shows its timings.

## How it's built

`build.sh` puts `lib.sh` in front of each script and writes its data (role prompts, and crew's settings from `crew/settings.sh`) to `share/agent-tools`. `default.nix` and the Homebrew formula in [irfancoder/homebrew-tools](https://github.com/irfancoder/homebrew-tools) both run it:

```bash
./build.sh <out> team herdr-wt --bash <bash 4+> --path <dirs to put first on PATH>
```

To release: set `VERSION` to `X.Y.Z` (what `team version` and `crew version` print) and merge it, tag `vX.Y.Z` here, then update `url` and `sha256` in the tap's `team`, `crew` and `herdr-wt` formulae.
