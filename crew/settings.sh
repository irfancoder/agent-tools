#!/usr/bin/env bash
# settings.sh <role>: prints that crew role's Claude Code settings as JSON.
# build.sh runs it once per role at build time, for Nix and Homebrew alike.
# Needs bash 4 and jq.
set -euo pipefail
ui_name=crew
# shellcheck source=../lib.sh
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh" # for timings_hooks
role="${1:?usage: settings.sh <lead|builder|reviewer>}"

# The builders and reviewers run in dontAsk mode: anything not allowed
# here (or in the repo's own .claude/settings.json) is refused, so nothing
# waits on an approval. The lead runs in auto mode, so it can put a decision
# to the owner (AskUserQuestion), and auto mode's classifier judges what isn't
# allowed here instead of refusing it outright.
# Managed settings (homenix's claude-code.nix) still apply on top. These
# rules keep agents on the expected path and stop accidents; they aren't a
# security boundary (node or pnpm can run anything). The boundary is the
# repo-scoped token, plus branch protection where GitHub allows it (a
# private repo needs a paid plan), which `crew start` sets up if it can.
# The push rules in deny are a fast path: `crew hook` is the push guard.
# with <prefix> <word>...: appends "<prefix> <word>" to bash_cmds for each word.
bash_cmds=()
with() { local p="$1" w; shift; for w in "$@"; do bash_cmds+=("$p $w"); done; }

allow=(Read Edit Write Glob Grep WebSearch WebFetch Task Agent TodoWrite)
# The skills the roles run: /impeccable for design work and its detector,
# /product-translate for the product layer (.agent/product/, agent-kit's).
# The builder's /simplify is in its extras.
for k in impeccable product-translate; do allow+=("Skill($k)" "Skill($k *)"); done
# impeccable's own launcher, which its setup (`<skill dir>/scripts/impeccable
# context`), detect and shot steps run. The skill dir is an absolute path
# known only at run time (~/.claude/skills on homenix, .agents/skills in a
# repo that vendors it), hence the leading *. The bare form is separate: a
# trailing " *" only matches no arguments when it's the rule's only wildcard.
# team allows the same two rules (its --settings).
allow+=("Bash(*skills/impeccable/scripts/impeccable)" "Bash(*skills/impeccable/scripts/impeccable *)")

with git status diff log show fetch switch checkout branch rev-parse add ls-tree "worktree list" \
  commit push rebase restore stash merge-base ls-files rm mv clone
with "gh pr" list view create edit ready comment checkout diff close checks
# Reading issues (the goal and your decisions live there); only the lead
# writes them (its extras).
with "gh issue" view list
# Talking to crewmates, never starting or ending terminals.
with hc send ls get read wait
# crew report: the line crew tick reads; crew ask: a question file for the owner.
with crew check-features status pause env agent report ask dev
# Its own dev servers: crew dev runs them as a background task, and TaskStop
# (KillShell, its older name) ends one. kill and lsof are for a stray server
# on the slot's own ports; the preamble keeps them to those.
allow+=(TaskStop KillShell TaskOutput)
bash_cmds+=(
  # npm, yarn and bun for adopted repos that use them; they and python3 can run anything, as pnpm can.
  pnpm npx npm yarn bun node python3 ./.agent/init.sh .agent/init.sh
  cd ls cat head tail wc grep rg find jq mkdir cp mv echo
  date test sort diff "chmod +x" pwd touch kill lsof ps
  # rm: a probe file a reviewer wrote (node and python3 can delete anything anyway).
  rm
)
with curl http://localhost http://127.0.0.1
with "curl -s" http://localhost http://127.0.0.1
for c in "${bash_cmds[@]}"; do allow+=("Bash($c:*)"); done

# Only the lead asks the owner anything; the others send it their questions
# (see "Questions for the owner" in the preamble).
case "$role" in
  # The lead manages the issues: the owner's channel, as its reports are.
  # crew send: a task for a slot, in a fresh context, for what crew tick
  # doesn't route; crew merge: its plan/ and lead/ PRs; crew gate <PR>: a head's gate result;
  # crew reopen: the tick back on after DONE or BLOCKED, for new work.
  lead) for s in create edit comment close reopen; do allow+=("Bash(gh issue $s:*)"); done
    allow+=(AskUserQuestion "Bash(crew send:*)" "Bash(crew merge:*)" "Bash(crew gate:*)" "Bash(crew reopen:*)") ;;
  # crew gate: its own PR head's gate, before gh pr ready. crew e2e is the
  # whole suite, one run on the machine at a time: a reviewer's on a SUITE PR,
  # and the main check, which builders take too when idle.
  builder) allow+=("Skill(simplify)" "Skill(simplify *)" "Bash(crew gate:*)" "Bash(crew e2e:*)") ;;
  # crew verdict records the review and queues the merge. Nobody merges a
  # feature by hand.
  reviewer) allow+=("Bash(crew verdict:*)" "Bash(crew e2e:*)") ;;
  *) echo "settings.sh: unknown role: $role" >&2; exit 1 ;;
esac

deny=(
  # Not --force-with-lease, which crew hook allows on a feat/ branch.
  "Bash(git push --force)" "Bash(git push --force *)" "Bash(git push -f:*)" "Bash(git push origin main:*)"
  "Bash(git push origin HEAD:main:*)" "Bash(*--no-verify*)"
  "Bash(gh pr merge:*)" "Bash(gh api:*)" "Bash(gh repo:*)" "Bash(gh secret:*)" "Bash(gh auth:*)" "Bash(sudo:*)"
  "Bash(hc run:*)" "Bash(hc kill:*)" "Bash(hc rm:*)" "Bash(hc server:*)"
  "Read(~/.config/crew/**)"
  # The usual env files with secrets in them, but not .env.example (or
  # .sample, .template), which the builder updates when it adds a variable.
  # A deny can't carve out an exception, so the secret ones are listed.
  "Read(./.env)" "Read(./.env.local)" "Read(./.env.*.local)" "Read(./.env.dev)" "Read(./.env.development)"
  "Read(./.env.test)" "Read(./.env.staging)" "Read(./.env.prod)" "Read(./.env.production)"
)
[ "$role" = lead ] || deny+=(AskUserQuestion)

# Playwright's ldd check before a launch can't see nix-ld's libraries on
# NixOS, so it fails although the browser runs (homenix also sets this
# system-wide, but crew terminals don't read the login env).
# The hook runs before every tool call: it refuses the call while `crew pause`
# is on, checks feature_list.json before a `git commit`, and refuses a push to
# main or a force push (see `crew hook`). `crew time`, on each message and each
# turn's end, records how long the role works (see `crew times`).
list() { jq -cn '$ARGS.positional' --args "$@"; }
jq -cn --argjson allow "$(list "${allow[@]}")" --argjson deny "$(list "${deny[@]}")" --argjson timings "$(timings_hooks)" '{
  env: { PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS: "1" },
  hooks: ({ PreToolUse: [ { hooks: [ { command: "crew hook", type: "command" } ], matcher: "*" } ] } + $timings),
  permissions: { $allow, $deny }
}'
