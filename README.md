# agent-tools

Claude Code agent teams that run as terminals in the [Herdr](https://herdr.dev) app, so you can watch every agent work.

| Tool | Use it to | You talk to |
|---|---|---|
| **`reka`** | settle a UI design before anyone codes it | **ux**, one design agent |
| **`team`** | take a ticket to an open pull request, on any repo | the **lead**; it plans, and directs a builder and reviewer |
| **`crew`** | build a whole goal hands-off, on an [agent-kit](https://github.com/irfancoder/agent-kit) repo | the **lead**, only to agree the goal and answer decisions |
| **`herdr-wt`** | make a git worktree in Herdr's layout | nobody: the others use it |

They chain: `reka` designs it, and `team` builds it from the design.

## Install

```bash
brew install irfancoder/tools/reka   # or team, or crew
```

Each one brings `herdr-wt` with it. With Nix: `nix profile add github:irfancoder/agent-tools#reka` (or `#team`, `#crew`).

### Before the first run

1. **Herdr**: install the app and add this machine. That gives you `hc`.
2. **Claude Code**: [install it](https://claude.com/claude-code) and sign in.
3. **GitHub**: `gh auth login`, then `gh auth setup-git`. Set git's `user.name` and `user.email`.
4. **Trust the worktrees folder**, once: `mkdir -p ~/.herdr/worktrees && cd ~/.herdr/worktrees && claude`, accept, and exit.
5. **For `reka`**: `reka impeccable use tested` installs the [impeccable](https://impeccable.style) skill.

Run every tool from a terminal inside the Herdr app.

## reka: design it first

<img src="docs/img/reka-help.svg" alt="reka help: usage, how a design goes, models" width="760">

```bash
cd my-app && reka start
```

ux opens in its own tab. Tell it what you want designed.

1. **Plan**: ux asks about the problem and shows you a UX plan to approve.
2. **Pick**: you compare concepts on impeccable's decision page, steer or re-roll, and lock one.
3. **Prototype**: ux builds the locked concept as one clickable page with every screen and state. You approve it or ask for changes.
4. **Hand off**: ux opens a `design/<id>` pull request with screenshots of the design in its description. The screenshots live on the repo's `reka-shots` branch, never in the design itself: agents build from its prototype's markup.

Two modes, picked at the start:

- **feature**: a design inside the app's existing look. It ships as [`.design/<id>/`](docs/design-format.md), which `team`'s lead can take as a ticket.
- **direction**: the app's overall look. It ships as `DESIGN.md`, and whoever builds it changes the token files.

ux never touches the app's code, and your checkout is left alone. Session files (brief, plan, prototype, screenshots) live in `~/.herdr/worktrees/<repo>/.reka/<id>/`. A new ux offers to resume an unfinished session.

- **One reka per repo.** It can run next to a `team` on the same repo. `hc kill reka-<repo>-ux` ends it.
- **impeccable versions.** `reka impeccable` shows the installed and tested versions. `reka impeccable use <tested|latest|x.y.z>` installs one. `reka start` warns when they differ but never installs on its own.

## team: ticket to pull request

<img src="docs/img/team-help.svg" alt="team help: usage, modes, models, the team" width="760">

```bash
cd my-app && team start
```

The lead opens in its own tab, with the builder and reviewer side by side in a second tab. Give the lead a ticket in one of three ways: paste it, describe what you want, or point it at an approved design in `.design/`.

The lead asks one question at a time, shows you the ticket it will work from, and writes the plan itself. It then takes the ticket to an open pull request. Only the lead talks to you, and the builder's questions come through it.

- **Any repo** with a GitHub remote. It runs the checks your `CLAUDE.md` or `AGENTS.md` names.
- **`--mode branch`** (default): each ticket gets a branch in your checkout. The checkout must be clean, and it's busy until the ticket is done.
- **`--mode worktree`**: each ticket gets its own worktree and Herdr space. Your checkout is left alone.
- **Branches** are named `<your GitHub login>/<ticket>-<slug>`. Handoff files go in `.agent-cycles/`, which is never committed, and a new lead offers to resume.
- **One team per repo.** `hc kill team-<repo>-lead` ends all three.

**What the agents run.** Everything a script can check is a `team` command rather than a rule in a prompt: `team init` makes the branch, `team lint-plan` checks the plan, the builder logs its checks with `team run-check`, and `team pre-review` refuses a dirty tree or red checks before the reviewer is woken. It also picks the review's tier (fast or deep) and scope (full or re-review). `team verdict` won't let a review pass with a must-fix in it. `team help` lists them all. Each helper's prompt is only the slice for its task: `team clear` restarts the builder on `build-new` or `build-fix` and the reviewer on `review-full` or `review-delta`, each after a short shared preamble, with the UI rules (`roles/ui-addon.md`) added only on UI tickets.

**`.team.json`** (optional, in the repo): `sensitive_paths`, globs that make a review deep (default: `**/auth/**`, `**/permissions/**`, `**/billing/**`, `**/migrations/**`, `**/schema.*`), and `detect_url`, the dev-server routes impeccable's detector checks on UI tickets.

## crew: a self-driving team

<img src="docs/img/crew-help.svg" alt="crew help: get going, run it, options, the crew" width="760">

```bash
crew new my-app --start      # a new agent-kit project, on GitHub, with a crew on it
crew adopt                   # or bring an existing repo into agent-kit's layout
```

Agree the goal with the lead, then leave it. The lead writes the plan, then a pool of builders (two by default) and a reviewer build, review and merge it feature by feature. `crew tick`, a script and not a model, routes the work each minute and on every report:

- It holds each ready PR to its **gate**. The builder runs `crew gate` on the head it pushed, in its own session: check-features, the product layer, the hooks or unit tests, and the PR's own e2e specs with the smoke tests, then the review's tier (fast or deep) and scope (full or re-review). A ready PR with no passing gate on its head goes back to draft.
- It hands work to idle slots, each in a fresh context on the **prompt slice** for that task (`build-new`, `build-fix`, `review-full`, `review-delta`, `review-final`). Two builders work in parallel only on features marked `parallel_ok` whose `touches` don't overlap.
- It **merges** passed PRs one at a time. A PR is rebased first if main has moved.
- It drops merge jobs whose PR has since closed or moved to a newer head, so no time goes on a commit that can't merge.
- It never runs the gate or the whole e2e suite itself; only merges run in the background. When a PR touches a Risky feature or a sensitive path (auth, migrations, permissions, billing, or the project's `sensitive_paths`), its reviewer runs it on the head under review with `crew e2e`, and its PASS needs it green; a re-review with a small delta skips it once an earlier head passed it. Every 3 code merges (not plan/ or lead/ PRs, which change `.agent/` only), an idle slot gets the main check: the whole suite on main. The agent runs it as a background task and owns it until it ends, and stops it once its result can't matter. On this machine, only one full e2e run happens at a time.
- It **wakes the lead** only for what needs judgment: your questions, re-plans, stalls, crashes and the DONE check.
  A wake reuses the lead's current context while that is still cached (under 55 minutes since its last call) and under 60K tokens (`CREW_LEAD_KEEP`); otherwise the lead starts fresh.

Every agent starts without your own skills, plugins and claude.ai connectors (all but `impeccable` and `product-translate`), so each fresh context loads about a third fewer tokens. Your settings, CLAUDE.md and the repo's own skills and `.mcp.json` still apply.

**The product layer.** agent-kit projects carry `.agent/product/`: what the app does now, in plain language, for you, a client, or a PM agent writing tickets without reading the code. The `product-translate` skill (in the project's `.claude/skills/`) holds its format. The crew keeps it current: the lead bootstraps it with you at kickoff for an adopted app, and names in each feature the product features it changes (`product`). The builder updates those files in the same PR (`crew gate` fails a feature PR that doesn't touch them), and the reviewer checks them against what it walked. A PM agent reads it first and the code only as a last resort, and records what it had to find there.

Review state, run logs and `e2e-green` live on a `crew-state` branch, so main changes only when real work merges.

A question only you can answer comes to the lead's terminal and also arrives as a `needs-decision` issue. That feature waits for you while the crew carries on with the rest. `crew status` shows every crew, and `crew stop`, `resume` and `pause` control them. `crew help` has the rest.

Once the crew is DONE (or BLOCKED), the tick stops. For more work, run `crew reopen <repo>`, or tell the lead in its terminal and it runs `crew reopen` itself. The tick comes back on (with the whole crew, if it was stopped), and the lead agrees the new work with you. It then merges a `plan/reopen-<n>` PR that extends `GOAL.md`, adds features and sets STATUS back to RUNNING, and the tick builds the new features. `crew reopen --cancel` drops it. Each reopen counts as a new run for `crew usage`.

## Models and timings

**Models.** Leads and ux run Opus, and builders run Sonnet. Reviewers run Sonnet for a fast review and Opus for a deep one (auth, money, migrations, large changes) and the final pass. A script picks the tier: `team pre-review` in team, and crew's gate in crew. To change any of that for one machine, add lines like `builder opus` or `reviewer-fast opus` to `~/.config/agent-tools/models`. To change it for one start, pass `--model builder=opus`. `crew models` (or `team models`, `reka models`) shows each role's model, and `crew models set builder=opus` or `crew models reset` changes the file for you. All three tools share it.

**Providers.** A role can run on a model that Anthropic doesn't serve: a local model server, or an LLM gateway. Any endpoint that speaks Anthropic's Messages API (`/v1/messages`) works. An endpoint that only speaks OpenAI's API needs a translating proxy in front of it. Add the endpoint once per machine, then use its name as a role's model:

```sh
crew providers add local --url http://localhost:8080 --model my-model-id --context 32768 --parallel 1
crew providers check local        # a one-token call, as Claude Code would make it
crew models set builder=local reviewer-fast=local
```

The agent is still Claude Code, with the same prompts, hooks and settings. It is only pointed at the endpoint for that one process. Every call goes there, including background calls and subagents, and an `ANTHROPIC_API_KEY` in your environment is never sent to it. The providers are kept in `~/.config/agent-tools/providers`, beside `models`. Keys aren't stored there: for an endpoint that needs one, pass `--token-env MY_KEY` and keep the key in that variable.

- `--context` tells Claude Code how big the model's window is, so it compacts in time.
- `--parallel` is how many requests the endpoint serves at once.

Auto mode's safety check runs on Anthropic's side, and a provider can't pass it through. So a role that normally runs in auto mode runs in `acceptEdits` mode while it's on a provider: the team's roles, the crew lead and reka's ux. It can still ask you questions. A command its settings don't allow waits for your answer in its terminal. Answer **Yes**: the highlighted default, "switch to auto mode", leaves the agent stuck, because auto mode can't run on a provider. The same role is back in auto mode whenever it runs on an Anthropic model. crew's builders and reviewers always run in `dontAsk` mode with an allow-list, so a provider changes nothing for them. That makes them the best fit for a local model.

A start checks every provider it uses before any agent starts, and stops if one doesn't answer. It warns when the lead runs on a provider, when a role moves from auto mode to `acceptEdits`, when a context is under 64K, and when more agents use a provider than its `--parallel`. A small context matters because Claude Code compacts at about half the window, and a role starts at 13K tokens or more: a 32K model compacts about every turn, and 64K works. `crew usage` counts a provider's tokens but doesn't price them.

**Timings.** Every agent logs when each turn starts and ends, on your machine only (`~/.local/state/agent-tools/<repo>/timings.jsonl`). `team times`, `crew times <repo>` and `reka times` show:

- where each role's time goes, with reviews split into first reviews, short re-reviews and full re-reviews, as the reviewer reports them
- how long finished work waits for review
- how long each ticket takes end to end

**Usage.** `team usage` and `crew usage <repo>` read the agents' Claude Code transcripts and show each role's tokens and context per call, and what they would cost at Claude API prices. A Checks section shows how often each role ran the e2e tests, the unit tests and the git hooks, and how long they took. On the Claude plan that isn't a bill, but tokens are what run into the plan's usage limits. A crew writes its run's report to its folder when it finishes.

## Designs

[`.design/`](docs/design-format.md) is the format `reka` writes: a design's screens, states, copy and acceptance checks, kept in the repo. An engineer, any coding agent or `team`'s lead can build from it.

## Development

`build.sh` puts `lib.sh` in front of each script and writes its data (role prompts, crew's settings) to `share/agent-tools`. Nix (`default.nix`) and the [Homebrew tap](https://github.com/irfancoder/homebrew-tools) both run it:

```bash
./build.sh <out> team crew reka herdr-wt --bash <bash 4+> --path <dirs to put first on PATH>
```

**Release.**
1. Set `VERSION` to `X.Y.Z` and merge it. First check that every tool builds with Nix, which runs shellcheck on each built script: `nix build --no-link .#team .#crew .#reka .#herdr-wt`.
2. Tag `vX.Y.Z`.
3. In the tap, run `bin/update-agent-tools`. It points the `team`, `crew`, `reka` and `herdr-wt` formulae at the new tag.

**The images above** come from the tools' real output. After changing a help text, run `bash docs/img/render.sh` to redraw them.
