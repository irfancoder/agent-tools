# lib.sh: what `team` and `crew` share, their look included. Nix puts it in
# front of each script. Colour and motion only on a terminal (and never with
# NO_COLOR), so what the agents read through their Bash tool stays plain text.
# Each script sets ui_name (its name) and ui_accent (256-colour codes for its
# banner's gradient) before calling anything here.

# Decided once, here: inside $(...) stdout is a pipe, so a later [ -t 1 ] lies.
ui_out="" ui_err=""
if [ -z "${NO_COLOR:-}" ] && [ "${TERM:-dumb}" != dumb ]; then
  if [ -t 1 ]; then ui_out=1; fi
  if [ -t 2 ]; then ui_err=1; fi
fi
# ui_c <sgr> <text>: text in a colour, on stdout. ui_ce: the same, for stderr.
ui_c() { if [ -n "$ui_out" ]; then printf '\033[%sm%s\033[0m' "$1" "$2"; else printf %s "$2"; fi; }
ui_ce() { if [ -n "$ui_err" ]; then printf '\033[%sm%s\033[0m' "$1" "$2"; else printf %s "$2"; fi; }
ui_bold() { ui_c 1 "$*"; }
ui_dim() { ui_c 2 "$*"; }
ui_accent_c() { ui_c "1;38;5;${ui_accent%% *}" "$*"; }

# The banner: the name in block letters, one gradient step per letter. Shown
# once a run; later calls (crew new going on into a start) get a rule instead.
ui_banner() { # ui_banner <tagline>
  if [ -n "${ui_bannered:-}" ]; then printf '\n%s %s\n\n' "$(ui_accent_c '──')" "$(ui_bold "$1")"; return; fi
  ui_bannered=1
  # Only the letters of "crew", "team" and "reka".
  local -A top=([c]='▄▀▀' [r]='█▀▄' [e]='██▀' [w]='█   █' [t]='▀█▀' [a]='▄▀▄' [m]='█▄ ▄█' [k]='█▄▀')
  local -A bot=([c]='▀▄▄' [r]='█▀▄' [e]='█▄▄' [w]='▀▄▀▄▀' [t]=' █ ' [a]='█▀█' [m]='█ ▀ █' [k]='█ █')
  local colours=() i l sgr line1="" line2=""
  read -ra colours <<<"$ui_accent"
  for ((i = 0; i < ${#ui_name}; i++)); do
    l="${ui_name:i:1}" sgr="1;38;5;${colours[i % ${#colours[@]}]}"
    line1+="$(ui_c "$sgr" "${top[$l]}") "
    line2+="$(ui_c "$sgr" "${bot[$l]}") "
  done
  printf '\n  %s\n  %s  %s\n\n' "$line1" "$line2" "$(ui_dim "$1")"
}

# The roles, each with its own mark and colour: the one you talk to (◆),
# the ones that make (▲) and judge (■); a crew's slots (builder-2) take their role's.
ui_role() { # ui_role <role> [width]: its mark and name, coloured, padded to width
  local sgr text
  case "$1" in
    lead|ux) sgr='1;35' text="◆ $1" ;;
    builder*) sgr='1;32' text="▲ $1" ;;
    reviewer*) sgr='1;33' text="■ $1" ;;
    *) sgr=0 text="$1" ;;
  esac
  ui_c "$sgr" "$(printf "%-${2:-0}s" "$text")"
}
ui_roles() { # this tool's roles (model_roles), in order
  local r line=""
  for r in $model_roles; do line+="$(ui_role "$r")  "; done
  printf '  %s\n' "${line%  }"
}
# A status (Herdr's agent states, systemd's unit states), coloured by what it
# means for you.
ui_state() {
  case "$1" in
    working) ui_c 33 "$1" ;;
    idle|done|running|active) ui_c 32 "$1" ;;
    blocked|failed) ui_c 31 "$1" ;;
    *) ui_dim "$1" ;;
  esac
}

# Messages. Without a terminal they're plain lines an agent can read.
ui_step() { printf '%s %s\n' "$(ui_accent_c '▸')" "$*"; }
ui_ok() { printf '%s %s\n' "$(ui_c '1;32' '✓')" "$*"; }
ui_fail() { printf '%s %s\n' "$(ui_c '1;31' '✗')" "$*"; }
ui_warn() { printf '%s %s\n' "$(ui_ce '1;33' '!')" "$*" >&2; }
ui_hint() { printf '  %s\n' "$(ui_dim "$*")"; }
ui_kv() { printf '  %s %s\n' "$(ui_dim "$(printf '%-10s' "$1")")" "$2"; }
ui_done() { printf '\n%s%s\n' "$(ui_bold "$1")" "${2:+ $2}"; } # ui_done <headline> [rest]
die() {
  if [ -n "$ui_err" ]; then printf '%s %s\n' "$(ui_ce '1;31' '✗')" "$*" >&2
  else printf '%s: %s\n' "$ui_name" "$*" >&2; fi
  exit 1
}

# ui_wait <label> <pid>: wait for a background job with a spinner, then ✓ or ✗.
# Returns the job's exit status.
ui_wait() {
  local label="$1" pid="$2" i=0 rc=0 f frames=()
  if [ -n "$ui_out" ]; then
    for f in ⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏; do frames+=("$(ui_accent_c "$f")"); done
    while kill -0 "$pid" 2>/dev/null; do
      printf '\r\033[K%s %s' "${frames[i++ % 10]}" "$label"
      sleep 0.1
    done
    printf '\r\033[K'
  fi
  wait "$pid" || rc=$?
  if [ "$rc" = 0 ]; then ui_ok "$label"; else ui_fail "$label"; fi
  return "$rc"
}
# ui_version: the release this build came from (build.sh sets AGENT_TOOLS_VERSION
# from VERSION); "dev" when the script runs unbuilt.
ui_version() { echo "v${AGENT_TOOLS_VERSION:-dev}"; }
# ui_help <tagline> <<'EOF' ... EOF: the banner, then a help text in which
# "  cmd args  description" lines (two spaces end the command) get the command
# in bold, "# Heading" lines become headings, and deeper-indented lines are dim.
ui_help() {
  ui_banner "$1 · $(ui_version)"
  local line
  while IFS= read -r line; do
    if [[ "$line" == '# '* ]]; then
      printf '%s\n' "$(ui_accent_c "${line#\# }")"
    elif [[ "$line" =~ ^(\ \ [^\ ]+(\ [^\ ]+)*)(\ {2,}.*)$ ]]; then
      printf '%s%s\n' "$(ui_bold "${BASH_REMATCH[1]}")" "$(ui_dim "${BASH_REMATCH[3]}")"
    elif [[ "$line" =~ ^\ {10,} ]]; then
      printf '%s\n' "$(ui_dim "$line")"
    else
      printf '%s\n' "$line"
    fi
  done
}
# ui_render_md: on a terminal, turns Markdown headings, **bold**, and pipe tables
# into aligned, coloured terminal output. Piped or redirected: passes through as-is.
ui_render_md() {
  if [ -z "$ui_out" ]; then cat; return; fi
  local acc="${ui_accent%% *}"
  awk -v acc="$acc" '
    BEGIN {
      rst = "\033[0m"; bold = "\033[1m"; dim = "\033[2m"
      h1 = "\033[1;38;5;" acc "m"
      in_tbl = 0; nrows = 0; ncols = 0
    }
    function strip_md(s) { gsub(/\*\*/, "", s); return s }
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function flush_tbl(    r, c, i, val, pad, line, is_bold, sep) {
      if (!in_tbl) return
      for (c = 1; c <= ncols; c++) w[c] = 0
      for (r = 1; r <= nrows; r++) {
        if (r == 2 && is_sep[r]) continue
        for (c = 1; c <= ncols; c++) {
          val = strip_md(cell[r, c])
          if (length(val) > w[c]) w[c] = length(val)
        }
      }
      for (r = 1; r <= nrows; r++) {
        if (r == 2 && is_sep[r]) {
          sep = "  "
          for (c = 1; c <= ncols; c++) {
            for (i = 0; i < w[c]; i++) sep = sep "─"
            if (c < ncols) sep = sep "──"
          }
          print dim sep rst
          continue
        }
        line = "  "
        for (c = 1; c <= ncols; c++) {
          val = cell[r, c]
          is_bold = (r == 1 || index(val, "**") > 0)
          val = strip_md(val)
          pad = sprintf("%*s", w[c] - length(val), "")
          if (align[c] == "r") val = pad val
          else if (c < ncols) val = val pad
          if (is_bold) val = bold val rst
          line = line val (c < ncols ? "  " : "")
        }
        print line
      }
      in_tbl = 0; nrows = 0; ncols = 0; blank = 0
      delete cell; delete is_sep; delete align; delete w
    }
    /^\|.*\|[ \t]*$/ {
      in_tbl = 1; nrows++
      s = $0; sub(/^\|/, "", s); sub(/\|[ \t]*$/, "", s)
      n = split(s, parts, /\|/)
      if (n > ncols) ncols = n
      sep_row = 1
      for (c = 1; c <= n; c++) {
        v = trim(parts[c])
        cell[nrows, c] = v
        if (v !~ /^:?-+:?$/) sep_row = 0
      }
      if (nrows == 2 && sep_row) {
        is_sep[nrows] = 1
        for (c = 1; c <= n; c++) {
          align[c] = (cell[nrows, c] ~ /:$/) ? "r" : "l"
        }
      }
      next
    }
    {
      flush_tbl()
      # A heading gets one blank line above it, whether or not the source has one.
      if ($0 ~ /^##? /) {
        sub(/^##? /, "")
        printf "%s%s%s%s\n", (NR > 1 && !blank ? "\n" : ""), h1, $0, rst
        blank = 0
      } else {
        gsub(/\*\*([^*]+)\*\*/, bold "&" rst)
        gsub(/\*\*/, "")
        print
        blank = ($0 == "")
      }
    }
    END { flush_tbl() }
  '
}

# --- shared checks --------------------------------------------------------
# repo_slug <repo>: its folder name, lower case, letters, digits and dashes,
# at most 20: what its terminals are named after.
repo_slug() {
  local s; s="$(basename "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^[^a-z]+//; s/-+$//' | cut -c1-20)"
  echo "${s:-repo}"
}
default_branch() { # default_branch <repo>: origin's default branch, main if unknown
  local d; d="$(git -C "$1" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
  echo "${d#origin/}"
}
main_checkout() { git -C "$1" worktree list --porcelain | sed -n '1s/^worktree //p'; } # names the repo
this_repo() { git rev-parse --show-toplevel 2>/dev/null || die "$PWD isn't a git repo; cd into one"; }
# Claude asks whether to trust a folder it hasn't seen, and the answer covers
# everything below it (a git repo only covers that repo). Agents can't wait on
# that, so check a plain folder (a crew's, or team's worktree folder) first.
require_trust() { # require_trust <dir> <what to trust, for the message>
  mkdir -p "$1"
  local p up=(); p="$(realpath "$1")"
  while :; do up+=("$p"); [ "$p" != / ] || break; p="$(dirname "$p")"; done
  jq -e '[.projects[$ARGS.positional[]].hasTrustDialogAccepted] | any' --args "${up[@]}" < "$HOME/.claude.json" >/dev/null 2>&1 \
    || die "Claude doesn't trust $1 yet. Once: cd $2 && claude, accept the trust question, and exit."
}

# --- hc (herdr-core): where the agents run --------------------------------
# hc comes with the Herdr app (~/.local/bin), not with this package, and may
# not be on PATH (homenix's core doesn't put ~/.local/bin there).
hc_bin="$(command -v hc 2>/dev/null || echo "$HOME/.local/bin/hc")"
hc() { "$hc_bin" "$@"; }
in_app() { [ -x "$hc_bin" ] && [ -n "${HC_TERMINAL_ID:-}" ]; }
# team and crew start agents in the app, so they run from one of its terminals.
require_app() {
  [ -x "$hc_bin" ] || die "hc (herdr-core) isn't installed: add this machine in the Herdr app first"
  in_app || die "run $ui_name from a terminal in the Herdr app"
}
# hc_id <prefix> <text>: a stable Herdr id for text (sp... a space, tb... a tab).
# A terminal labelled with an id the app doesn't know yet makes that space or tab.
hc_id() { printf '%s%s' "$1" "$(printf %s "$2" | git hash-object --stdin | cut -c1-32)"; }
my_space() { hc get "$HC_TERMINAL_ID" --json 2>/dev/null | jq -r '.labels["herdr.space"] // empty'; }
# hc_status <name>: idle, working, done, blocked or error; "starting" before
# the program first reports; empty if no such live terminal. (`hc get` has the
# status as {state, msg}; `hc ls` rows have just the state.)
hc_status() { hc get "$1" --json 2>/dev/null | jq -r 'select(.state == "live") | .status.state // "starting"' 2>/dev/null || true; }
# hc_clear <name>: clear an agent's context, and wait until it's done. Sent
# without this terminal's id: from an agent's terminal (a lead's), hc wraps the
# text in <hc from=...>, and a wrapped /clear reaches the agent as a message,
# not the command.
hc_clear() {
  env -u HC_TERMINAL_ID "$hc_bin" send "$1" /clear >/dev/null
  hc wait "$1" --timeout 60 >/dev/null 2>&1 || true
}
# hc_fresh <terminal> [<model>] [<prompt file>]: an agent in a fresh context,
# on that model and with that --append-system-prompt-file. Both as they are:
# hc_clear. Otherwise it restarts in place (name, folder, labels, parent) with
# them swapped in its command line. Never /model, which also saves the model
# as the user's default for every new session.
# shellcheck disable=SC2016 # a jq program
hc_swap='def set($f; $v): if $v == "" then . else (index($f) as $i | if $i then .[$i + 1] = $v else . + [$f, $v] end) end;
  def swapped: .argv | set("--model"; $m) | set("--append-system-prompt-file"; $p);'
# hc_same <terminal> [<model>] [<prompt file>]: it already runs on them.
hc_same() {
  hc get "$1" --json 2>/dev/null | jq -e --arg m "${2:-}" --arg p "${3:-}" "$hc_swap swapped == .argv" >/dev/null 2>&1
}
hc_fresh() {
  local info cwd name; local -a argv=() opts=()
  if hc_same "$@"; then hc_clear "$1"; return; fi
  info="$(hc get "$1" --json)" || return 1
  mapfile -t argv < <(jq -r --arg m "${2:-}" --arg p "${3:-}" "$hc_swap swapped[]" <<<"$info")
  mapfile -t opts < <(jq -r '(.labels | to_entries[] | select(.key | IN("herdr.seen", "where") | not) | "--label", "\(.key)=\(.value)"),
    (if .parent then "--parent=\(.parent)" else "--no-parent" end)' <<<"$info")
  name="$(jq -r '.name // empty' <<<"$info")" cwd="$(jq -r .cwd <<<"$info")"
  hc kill "$1" >/dev/null 2>&1 || true; hc rm "$1" >/dev/null 2>&1 || true
  hc run --bg --name "${name:-$1}" --cwd "$cwd" "${opts[@]}" -- "${argv[@]}" >/dev/null || return 1
  hc_ready "${name:-$1}"
}
# hc_running <key>=<value>: true if a live terminal has that label (team=<repo>,
# reka=<repo>, crew=<repo>: one of each per repo).
hc_running() { [ "$(hc ls --label "$1" --json 2>/dev/null | jq '.terminals | length' 2>/dev/null || echo 0)" -gt 0 ]; }
# hc_spawn <name> <cwd> <space> <tab> [hc run options...] -- <argv...>: start a
# program in the background as a named terminal in a tab of a space in the app
# (tab: any key; the same key is the same tab). It gets hc's folder and this
# shell's PATH (team, crew, herdr-wt), since a core's own PATH may lack them.
# Prints its address. A finished terminal with the same name is removed first.
hc_spawn() {
  local name="$1" cwd="$2" space="$3" tab="$4" opts=(); shift 4
  while [ "$1" != -- ]; do opts+=("$1"); shift; done; shift
  hc rm "$name" >/dev/null 2>&1 || true
  hc run --bg --json --name "$name" --cwd "$cwd" "${opts[@]}" \
    --label "herdr.space=$space" --label "herdr.tab=$(hc_id tb "$space:$tab")" -- \
    env "PATH=$(dirname "$hc_bin"):$PATH" "$@" | jq -r .address
}
# hc_rpc <request JSON>: one call to the core's API (`hc connect` speaks it).
hc_rpc() { printf '%s\n' "$1" | hc connect 2>/dev/null | head -n1; }
# hc_arrange <space> <tab key> <layout>: lay a tab's panes out as <layout>.
# The app gives each labelled terminal a pane of its own, side by side in the
# order it hears of them, and hc has no split command, so this rewrites the
# tab's tree in the app's layout document (the core's "herdr-app" doc, which
# the window follows). <layout> is a node: {"t": "<terminal address>"}, or
# {"id": "<unique in the tab>", "row"|"column": [<node>...]}, either with "w",
# its weight among its siblings. It waits (up to 20s) for the app to give each
# of those terminals a pane, keeps any other pane of the tab after them, and
# writes only over the version it read. Fails, changing nothing, if the window
# never shows them (the app isn't open).
hc_arrange() {
  local tb doc new i
  tb="$(hc_id tb "$1:$2")"
  for ((i = 0; i < 40; i++)); do
    doc="$(hc_rpc '{"jsonrpc":"2.0","id":1,"method":"doc.get","params":{"name":"herdr-app"}}')"
    # shellcheck disable=SC2016 # a jq program
    new="$(jq -c --arg sp "$1" --arg tb "$tb" --argjson spec "$3" '
      def want: [.. | objects | .t? // empty];
      def node($ids): (if has("t") then {id: $ids[.t], type: "block", content: {terminal: .t}}
        else (if has("row") then "row" else "column" end) as $k
          | {id: "\($tb)-\(.id)", type: $k, children: [.[$k][] | node($ids)]} end)
        + (if .w then {size: {weight: .w}} else {} end);
      .result as $r
      | first($r.value.spaces[]? | select(.id == $sp) | .tabs[] | select(.id == $tb)) as $tab
      | [$tab.root | .. | objects | select(.type == "block" and .content.terminal)] as $blocks
      | ($blocks | map({key: .content.terminal, value: .id}) | from_entries) as $ids
      | ($spec | want) as $want
      | select(all($want[]; $ids[.] != null))
      | [$blocks[] | select(.content.terminal as $t | $want | index($t) | not) | del(.size)] as $rest
      | ($spec | node($ids) | .id = $tb | if $rest == [] then . elif .type == "row" then .children += $rest
          else {id: $tb, type: "row", children: ([. + {id: "\($tb)-main"}] + $rest)} end) as $root
      | {jsonrpc: "2.0", id: 2, method: "doc.set", params: {name: "herdr-app", version: $r.version,
          value: ($r.value | (.spaces[] | select(.id == $sp) | .tabs[] | select(.id == $tb) | .root) = $root)}}' <<<"$doc" 2>/dev/null)" || new=""
    if [ -n "$new" ] && [ -n "$(hc_rpc "$new" | jq -r '.result.version // empty' 2>/dev/null)" ]; then return 0; fi
    sleep 0.5
  done
  return 1
}
# hc_ready <name>: wait until a new agent is ready for its first message.
# Claude asks whether to trust a folder it hasn't seen (each exact folder, once):
# that answer is yours, so say so and keep waiting while you answer it in the app.
hc_ready() {
  local st msg asked="" n=0
  while [ "$n" -lt 300 ]; do
    hc wait "$1" --timeout 30 --json >/dev/null 2>&1 || true
    IFS=$'\t' read -r st msg < <(hc get "$1" --json 2>/dev/null \
      | jq -r 'select(.state == "live") | [.status.state // "starting", .status.msg // "a question"] | @tsv' 2>/dev/null) || true
    case "${st:-}" in
      idle|done) return 0 ;;
      blocked) [ -n "$asked" ] || ui_warn "$1 asks: $msg. Answer it in the Herdr app."; asked=1 ;;
      # Some questions (trust a directory added with --add-dir) report nothing.
      starting) [ "$n" != 3 ] || ui_warn "$1 hasn't started yet: it may be asking something on screen. See it in the Herdr app." ;;
      working) ;;
      *) ui_warn "$1 didn't start (${st:-it ended}); see it in the Herdr app"; return 1 ;;
    esac
    sleep 2 # hc wait returns at once while blocked
    n=$((n + 1))
  done
  return 1
}
# ui_ready <role> <name>: hc_ready with the role's spinner (and its model).
# Start agents one at a time, each once the last is ready: the app places a
# new terminal in the order it hears of it, which is what keeps the panes in order.
ui_ready() { hc_ready "$2" & ui_wait "$(ui_role "$1" 12) $(ui_dim "$3")" $!; } # ui_ready <role> <name> <model>

# --- models ---------------------------------------------------------------
# Each role's Claude model: Opus where judgment matters most (the lead's
# calls, the plan, the review), Sonnet for the builder, which spends the most
# tokens and whose work the hooks, e2e and an Opus reviewer all check. Then
# ~/.config/agent-tools/models ("<role> <model>" lines) for this machine, then
# --model <role>=<model> for one start. Aliases (opus, sonnet) follow new versions.
# The reviewer runs Sonnet for a fast review (reviewer-fast) and Opus for a
# deep one and the final pass: team pre-review and crew's gate pick the tier.
# A tool with other roles (reka) sets model_roles (their order on screen),
# models and lead_role (the one you talk to) after this.
model_roles="lead builder reviewer" lead_role=lead
auto_roles="$model_roles" # the roles run in auto mode (crew's builders and reviewers run dontAsk)
model_keys="$model_roles reviewer-fast" # what a models file can set: the roles, and the reviewer's fast tier
declare -A models=([lead]=opus [builder]=sonnet [reviewer]=opus [reviewer-fast]=sonnet)
models_set() { # models_set <role>=<model>...
  local kv
  for kv in "$@"; do
    [[ "$kv" == *=?* ]] && [ -n "${models[${kv%%=*}]+x}" ] \
      || die "a model is <role>=<model>, the role being one of: $model_keys (got: $kv)"
    models[${kv%%=*}]="${kv#*=}"
  done
}
# --model <role>=<model> in a script's options: `--model|--model=*) take_model "$@"; shift "$took" ;;`
picks=() took=0
# shellcheck disable=SC2034 # took is read by the callers
take_model() {
  if [ "$1" = --model ]; then picks+=("${2:?--model needs <role>=<model>}"); took=2
  else picks+=("${1#--model=}"); took=1; fi
}
# models_resolve [saved file]: the defaults, then this machine's file, then a
# saved file (a crew's own), then the --model picks.
models_resolve() {
  models_from
  [ -z "${1:-}" ] || models_from "$1"
  models_set "${picks[@]}"
}
models_save() { local r; for r in $model_keys; do echo "$r ${models[$r]}"; done > "$1"; }
models_line() { local r line=""; for r in $model_keys; do line+="$r ${models[$r]}, "; done; printf %s "${line%, }"; }
review_model() { if [ "$1" = deep ]; then echo "${models[reviewer]}"; else echo "${models[reviewer-fast]}"; fi; } # review_model fast|deep
# models_from [file]: its "<role> <model>" lines, if it exists (default: this
# machine's, which all the tools share, so a role of another tool is skipped).
models_from() {
  local f="${1:-${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/models}" r m
  [ -f "$f" ] || return 0
  while read -r r m _; do
    case "$r" in ""|"#"*) continue ;; esac
    [ -n "${models[$r]+x}" ] || continue
    models_set "$r=$m"
  done < "$f"
}
models_file() { echo "${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/models"; }

# --- providers: models served elsewhere than Anthropic ----------------------
# A provider is any endpoint that speaks Anthropic's Messages API (a local
# model server, a gateway): ~/.config/agent-tools/providers, one per line,
#   <name> <base url> <model id> [token-env=<VAR>] [context=<tokens>] [parallel=<n>]
# A role whose model (in the models file, or --model) is a provider's name
# runs Claude Code on that provider; any other model runs on Anthropic. The
# agents start through `<tool> claude`, which reads its --model and, for a
# provider, points that one process at it, so a restart on another model (a
# review's tier) moves it to that model's provider too. No secret is kept
# here: token-env names the variable that holds the endpoint's key.
providers_file() { echo "${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/providers"; }
# provider_get <name>: sets p_url p_model p_token_env p_context p_parallel;
# fails if there's no such provider.
provider_get() {
  local f n u m kv rest; f="$(providers_file)"
  [ -f "$f" ] && [ -n "${1:-}" ] || return 1
  while read -r n u m rest; do
    [ "$n" = "$1" ] || continue
    p_url="${u%/}" p_model="$m" p_token_env="" p_context="" p_parallel=""
    for kv in $rest; do
      case "$kv" in
        token-env=*) p_token_env="${kv#*=}" ;;
        context=*) p_context="${kv#*=}" ;;
        parallel=*) p_parallel="${kv#*=}" ;;
      esac
    done
    return 0
  done < "$f"
  return 1
}
is_provider() { provider_get "$1"; } # is_provider <model>
# A model Anthropic serves: an alias, or a claude- id, with Claude Code's [1m].
anthropic_model() { [[ "$1" =~ ^(opus|sonnet|haiku|fable|opusplan|default|best|claude-[a-z0-9.-]+)(\[1m\])?$ ]]; }
# provider_line <name>: its line in the file, as it stands.
provider_line() { awk -v n="$1" '$1 == n' "$(providers_file)" 2>/dev/null || true; }

# `<tool> claude [claude args]`: what each agent runs instead of claude.
claude_exec() {
  local -a args=()
  local model="" a take="" i
  for a in "$@"; do
    if [ -n "$take" ]; then model="$a" take=""; args+=("$a"); continue; fi
    case "$a" in
      --model) take=1; args+=("$a") ;;
      --model=*) model="${a#--model=}"; args+=(--model "$model") ;;
      *) args+=("$a") ;;
    esac
  done
  if [ -n "$model" ] && provider_get "$model"; then
    # Auto mode's safety check runs on Anthropic's side, which a provider
    # can't reach: a role that runs in auto mode runs in acceptEdits there
    # (AskUserQuestion still works; a command its settings don't allow waits
    # for your answer). On an Anthropic model it's auto again.
    for i in "${!args[@]}"; do
      case "${args[i]}" in
        --model) args[i + 1]="$p_model" ;;
        --permission-mode) if [ "${args[i + 1]:-}" = auto ]; then args[i + 1]=acceptEdits; fi ;;
        --permission-mode=auto) args[i]=--permission-mode=acceptEdits ;;
      esac
    done
    # This process only: the endpoint, its key (a placeholder for one that
    # takes none), and that one model for every call, so nothing (background
    # calls, subagents, the opus/sonnet/haiku aliases) goes to Anthropic.
    # An Anthropic key in the environment never goes to the provider.
    unset ANTHROPIC_API_KEY
    export ANTHROPIC_BASE_URL="$p_url"
    if [ -n "$p_token_env" ]; then
      [ -n "${!p_token_env:-}" ] || die "provider $model takes its key from \$$p_token_env, which isn't set"
      export ANTHROPIC_AUTH_TOKEN="${!p_token_env}"
    else
      export ANTHROPIC_AUTH_TOKEN=none
    fi
    export ANTHROPIC_MODEL="$p_model" ANTHROPIC_DEFAULT_OPUS_MODEL="$p_model" ANTHROPIC_DEFAULT_SONNET_MODEL="$p_model" \
      ANTHROPIC_DEFAULT_HAIKU_MODEL="$p_model" CLAUDE_CODE_SUBAGENT_MODEL="$p_model" CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1 \
      CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC=1
    # Claude Code can't know an unknown model's window; told, it compacts in
    # time. It also keeps room for a whole reply in that window, 32K tokens
    # for a model it doesn't know: a quarter of the window, at most that.
    if [ -n "$p_context" ]; then
      export CLAUDE_CODE_MAX_CONTEXT_TOKENS="$p_context" \
        CLAUDE_CODE_MAX_OUTPUT_TOKENS="${CLAUDE_CODE_MAX_OUTPUT_TOKENS:-$((p_context / 4 < 32000 ? p_context / 4 : 32000))}"
    fi
  fi
  # The agent gets the PATH this tool was run with, not the tools it puts
  # first for itself (Nix's node, GNU sed): the project's own toolchain wins.
  export PATH="${AGENT_TOOLS_CALLER_PATH:-$PATH}"; unset AGENT_TOOLS_CALLER_PATH
  exec claude "${args[@]}"
}

# provider_check <name>: a one-token Messages call, as Claude Code would make
# it. Prints why it failed, if it did.
provider_check() {
  provider_get "$1" || { echo "no provider $1 in $(providers_file)"; return 1; }
  local code body excerpt key=none
  if [ -n "$p_token_env" ]; then
    key="${!p_token_env:-}"; [ -n "$key" ] || { echo "\$$p_token_env, its key, isn't set"; return 1; }
  fi
  body="$(mktemp)"
  # The key goes in on stdin (curl -K -), so `ps` never shows it.
  code="$(printf 'header = "authorization: Bearer %s"\n' "$key" | curl -sS -K - -m 60 -o "$body" -w '%{http_code}' \
    -X POST "$p_url/v1/messages" -H 'content-type: application/json' -H 'anthropic-version: 2023-06-01' \
    -d "$(jq -cn --arg m "$p_model" '{model: $m, max_tokens: 1, messages: [{role: "user", content: "hi"}]}')" 2>/dev/null)" || code=000
  excerpt="$(head -c 200 "$body" | tr '\n' ' ')"; rm -f "$body"
  case "$code" in
    200) return 0 ;;
    000) echo "$p_url didn't answer (unreachable, or no reply in 60s)" ;;
    401|403) echo "$p_url refused the key ($code)${p_token_env:+; check \$$p_token_env}" ;;
    404) echo "$p_url/v1/messages answered 404: the base url is wrong, or it doesn't speak Anthropic's Messages API" ;;
    *) echo "$p_url/v1/messages answered $code: $excerpt" ;;
  esac
  return 1
}

# models_preflight <role>...: before agents start, one role per agent (a
# crew's slots: lead builder builder reviewer). Every provider they use must
# answer, and every other model must be Anthropic's. Warnings: the lead on a provider, a role that runs in auto mode
# on one (acceptEdits there), a small context, and more agents on a provider
# than it serves at once.
models_preflight() {
  local r m seen why asking=""; local -A count=()
  for r in "$@"; do
    seen=" "
    for m in "${models[$r]}" $([ "$r" != reviewer ] || echo "${models[reviewer-fast]}"); do
      is_provider "$m" || anthropic_model "$m" \
        || die "the $r's model $m is neither a provider ($ui_name providers) nor an Anthropic model: was its provider removed?"
      if is_provider "$m" && [[ "$seen" != *" $m "* ]]; then
        seen+="$m " count[$m]=$((${count[$m]:-0} + 1))
        if [[ " $auto_roles " == *" $r "* && " $asking " != *" $r "* ]]; then asking+=" $r"; fi
      fi
    done
  done
  if is_provider "${models[$lead_role]}"; then
    ui_warn "the $lead_role runs on ${models[$lead_role]}, not on Anthropic: it makes the calls the others follow"
  fi
  if [ -n "$asking" ]; then
    asking="${asking# }"
    ui_warn "auto mode's safety check needs Anthropic, so on a provider these run in acceptEdits: ${asking// /, }. A command their settings don't allow waits for your answer in their terminal: answer Yes, never \"switch to auto mode\", which stalls them"
  fi
  for m in "${!count[@]}"; do
    why="$(provider_check "$m")" || die "provider $m: $why (see $ui_name providers check $m)"
    provider_get "$m"
    if [ -n "$p_context" ] && [ "$p_context" -lt 64000 ]; then
      ui_warn "provider $m has a ${p_context}-token context: Claude Code compacts at about half of it, and a role starts at 13K or more, so expect a compaction every turn or so (64K or more works better)"
    fi
    if [ -n "$p_parallel" ] && [ "${count[$m]}" -gt "$p_parallel" ]; then
      ui_warn "${count[$m]} agents use provider $m, which serves $p_parallel at a time: they'll wait on each other"
    fi
  done
}

# rewrite_config <file> <awk args...>: a config file, rewritten in place.
rewrite_config() {
  local f="$1" tmp; shift
  mkdir -p "$(dirname "$f")"; [ -f "$f" ] || : > "$f"
  tmp="$(mktemp "$f.XXXXXX")"
  awk "$@" "$f" > "$tmp" && mv "$tmp" "$f"
}
# The line keyed k (its first word) set to line, or dropped.
# shellcheck disable=SC2016 # awk programs
set_line='$1 == k { if (!done) print line; done = 1; next } { print } END { if (!done) print line }' drop_line='$1 != k'

# `<tool> models [set <role>=<model>... | reset [<role>...]]`: this machine's models.
models_cmd() {
  local f kv r m; local -a rs=(); f="$(models_file)"
  case "${1:-show}" in
    show) ;;
    set)
      shift; [ $# -gt 0 ] || die "usage: $ui_name models set <role>=<model>..."
      for kv in "$@"; do
        models_set "$kv"; r="${kv%%=*}" m="${kv#*=}"
        [[ "$m" =~ ^[^[:space:]]+$ ]] || die "a model has no spaces (got: $m)"
        is_provider "$m" || anthropic_model "$m" \
          || ui_warn "$m is neither a provider ($ui_name providers) nor an Anthropic model; the $r would ask Anthropic for it"
        rewrite_config "$f" -v k="$r" -v line="$r $m" "$set_line"
      done ;;
    reset)
      shift; rs=("$@"); [ ${#rs[@]} -gt 0 ] || read -ra rs <<<"$model_keys"
      for r in "${rs[@]}"; do
        [ -n "${models[$r]+x}" ] || die "no role $r here; the roles: $model_keys"
        if [ -f "$f" ]; then rewrite_config "$f" -v k="$r" "$drop_line"; fi
      done ;;
    *) die "usage: $ui_name models [set <role>=<model>... | reset [<role>...]]" ;;
  esac
  models_resolve ""
  for r in $model_keys; do
    m="${models[$r]}"
    if provider_get "$m"; then printf '  %s %s %s\n' "$(ui_role "$r" 17)" "$m" "$(ui_dim "→ $p_model at $p_url")"
    else printf '  %s %s %s\n' "$(ui_role "$r" 17)" "$m" "$(ui_dim "→ Anthropic")"; fi
  done
  ui_hint "$f"
}

# `<tool> providers [list | add ... | rm <name> | check [<name>...]]`: this machine's providers.
providers_cmd() {
  local f n u m rest; f="$(providers_file)"
  case "${1:-list}" in
    list)
      if [ -z "$(awk 'NF && $1 !~ /^#/' "$f" 2>/dev/null)" ]; then
        echo "No providers: every role runs on Anthropic."
        ui_hint "$ui_name providers add <name> --url <base url> --model <model id> adds one."
        return 0
      fi
      while read -r n u m rest; do
        case "$n" in ""|"#"*) continue ;; esac
        printf '  %s %s %s\n' "$(ui_bold "$n")" "$m" "$(ui_dim "at $u${rest:+  $rest}")"
      done < "$f"
      ui_hint "$f" ;;
    add)
      shift
      local name="${1:-}" url="" model="" extra="" was; [ $# -eq 0 ] || shift
      [[ "$name" =~ ^[a-z0-9][a-z0-9_.-]*$ ]] \
        || die "usage: $ui_name providers add <name> --url <base url> --model <model id> [--token-env <VAR>] [--context <tokens>] [--parallel <n>] (the name in lower case)"
      ! anthropic_model "$name" || die "$name is an Anthropic model's name; call the provider something else"
      while [ $# -gt 0 ]; do
        case "$1" in
          --url) url="${2:-}"; shift; shift || true ;;
          --model) model="${2:-}"; shift; shift || true ;;
          --token-env) [[ "${2:-}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || die "--token-env needs a variable's name"; extra+=" token-env=$2"; shift 2 ;;
          --context|--parallel) [[ "${2:-}" =~ ^[1-9][0-9]*$ ]] || die "$1 needs a number"; extra+=" ${1#--}=$2"; shift 2 ;;
          *) die "unknown argument: $1" ;;
        esac
      done
      url="${url%/}"; url="${url%/v1}"
      [[ "$url" =~ ^https?://[^[:space:]]+$ ]] || die "--url needs the base url, http(s)://host[:port] (Claude Code adds /v1/messages)"
      [[ "$model" =~ ^[^[:space:]]+$ ]] || die "--model needs the model id the provider serves"
      was="$(provider_line "$name")"
      rewrite_config "$f" -v k="$name" -v line="$name $url $model$extra" "$set_line"
      if [ -n "$was" ]; then
        ui_ok "provider $name updated"
        local opt opts dropped=""
        read -r _ _ _ opts <<<"$was"
        for opt in $opts; do [[ " $extra " == *" ${opt%%=*}="* ]] || dropped+=" $opt"; done
        [ -z "$dropped" ] || ui_warn "dropped from $name, as this add left them out:$dropped (add them again to keep them)"
      else ui_ok "provider $name added"; fi
      ui_hint "$ui_name providers check $name tries it; $ui_name models set builder=$name puts a role on it." ;;
    rm)
      local name="${2:?usage: $ui_name providers rm <name>}" users
      [ -n "$(provider_line "$name")" ] || die "no provider $name"
      users="$(awk -v n="$name" '$2 == n { print $1 }' "$(models_file)" 2>/dev/null | paste -sd, - | sed 's/,/, /g')"
      [ -z "$users" ] || die "$users still run on $name: $ui_name models set or reset them first"
      rewrite_config "$f" -v k="$name" "$drop_line"
      ui_ok "provider $name removed" ;;
    check)
      shift
      local -a names=("$@"); local why rc=0
      [ ${#names[@]} -gt 0 ] || mapfile -t names < <(awk 'NF && $1 !~ /^#/ { print $1 }' "$f" 2>/dev/null)
      [ ${#names[@]} -gt 0 ] || die "no providers to check"
      for n in "${names[@]}"; do
        if why="$(provider_check "$n")" && provider_get "$n"; then ui_ok "$n answers ($p_model at $p_url)"
        else ui_fail "$n: $why"; rc=1; fi
      done
      return "$rc" ;;
    *) die "usage: $ui_name providers [list | add <name> --url <u> --model <id> [...] | rm <name> | check [<name>...]]" ;;
  esac
}

# --- timings: how long each role takes ------------------------------------
# Each agent's UserPromptSubmit and Stop hooks append a line to
# ~/.local/state/agent-tools/<repo>/timings.jsonl: on this machine, never in a
# repo. `team times` and `crew times` read it. Machine-wide pauses (crew
# pause) go in pauses.jsonl beside it, so waits can leave them out.
timings_dir() { echo "${XDG_STATE_HOME:-$HOME/.local/state}/agent-tools"; }
timings_file() { echo "$(timings_dir)/$(basename "$1")/timings.jsonl"; } # timings_file <main checkout>
# An agent's hooks find its role and file in AGENT_TOOLS_ROLE and AGENT_TOOLS_TIMINGS.
# timings_hooks: the hooks' part of its settings: `<tool> time` on both events.
timings_hooks() {
  jq -cn --arg c "$ui_name time" '{hooks: [{type: "command", command: $c}]} as $h
    | {UserPromptSubmit: [$h], Stop: [$h]}'
}
# agent_settings: team's and reka's agents' Claude Code settings: the timing
# hooks, and impeccable's launcher allowed (its setup, detect and shot steps),
# which auto mode would otherwise refuse as an unknown binary that downloads
# its engine. Same rules as crew/settings.sh.
agent_settings() {
  jq -cn --argjson hooks "$(timings_hooks)" '{hooks: $hooks, permissions: {allow:
    ["Bash(*skills/impeccable/scripts/impeccable)", "Bash(*skills/impeccable/scripts/impeccable *)"]}}'
}
# `<tool> time`, the hook itself: the hook's JSON on stdin, one line out to the
# file. It prints nothing (a UserPromptSubmit hook's output goes into the
# agent's context) and never fails the agent's turn. A prompt keeps only its
# first line, without hc's <hc from=...> wrapper (or its closing tag): enough
# to tell the task.
time_hook() {
  local f="${AGENT_TOOLS_TIMINGS:-}" role="${AGENT_TOOLS_ROLE:-}"
  { [ -n "$f" ] && [ -n "$role" ] && { [ -d "${f%/*}" ] || mkdir -p "${f%/*}"; } \
    && jq -c --arg tool "$ui_name" --arg role "$role" "$(jq_defs)"'
      {ts: (now | floor), $tool, $role, session: .session_id}
      + if .hook_event_name == "UserPromptSubmit"
        then {event: "start", msg: ((.prompt // "") | sub("^\\s*<hc[^>]*>\\s*"; "") | split("\n")[0] | unwrap | .[:200])}
        else {event: "stop"} end' >> "$f"; } >/dev/null 2>&1 || true
}
# pauses_log pause <until> | pauses_log unpause: crew pause's history. <until>
# is what `paused` reads from crew's pause file: an ISO UTC minute, or "indefinite".
pauses_log() {
  mkdir -p "$(timings_dir)" && jq -cn --arg what "$1" --arg until "${2:-}" '
    {ts: (now | floor), event: $what}
    + if $what == "pause" and $until != "indefinite" then {until: ($until + ":00Z" | fromdateiso8601)} else {} end' \
    >> "$(timings_dir)/pauses.jsonl" 2>/dev/null || true
}

# timings_report <main checkout>: `<tool> times`. From the hooks' lines:
#   turns   a start and the stop after it, for one role
#   tasks   a role's run of turns on one task. A message that starts a task
#           (the leads' formats, in the role prompts) starts a new one; one
#           that doesn't, like a nudge or an answer, carries on the last. A
#           ticket's second build is a fix. A review is what the reviewer's
#           report says it was: "(re-review)", or "(full review)", which on a
#           ticket's second review or later is a "full re-review"; a report
#           without either (older crews) makes the second review a re-review.
#   tickets a feature id; a PR url counts as the feature that a message
#           naming both maps it to (the builder's "<id> ready: <url>").
#   waits   review wait: a build or fix ending to the review starting; fix
#           wait: a review ending to the fix starting. Pauses left out.
timings_report() {
  local f pauses; f="$(timings_file "$1")"
  [ -s "$f" ] || die "no timings yet for $(basename "$1") ($f): they start with the next $ui_name start"
  pauses="$(timings_dir)/pauses.jsonl"
  [ -f "$pauses" ] || pauses=/dev/null
  jq -nr --arg tool "$ui_name" --arg lead "$lead_role" --slurpfile pauses "$pauses" -f <(jq_defs; timings_jq) "$f" | ui_render_md
}
timings_jq() {
  cat <<'JQ'
def base: sub("[/.]+$"; "") | sub(".*/"; "");
def idre: "\\b[A-Za-z]+-[0-9]+\\b";
def prre: "https://\\S+?/pull/[0-9]+";
# A task's subject: a PR url ends at its number, an id loses the punctuation after it.
def subject: capture("^(?<u>\(prre))").u // sub("[.:,;)]+$"; "");
# The feature ids and PR urls a message names.
def names: [scan("\(idre)|\(prre)")];
def is($kinds): .kind as $k | $kinds | index($k) != null;
def building: is(["build", "fix"]);
def reviewing: .kind | endswith("review");
# The pause windows: each pause until its time, the next pause or an unpause.
def windows: $pauses | sort_by(.ts) | [., .[1:] + [null]] | transpose
  | map(select(.[0].event == "pause") | {from: .[0].ts, to: ([.[0].until // infinite, .[1].ts // infinite] | min)});
def paused($a; $b; $w): [$w[] | ([$b, .to] | min) - ([$a, .from] | max) | select(. > 0)] | add // 0;
# What a message starts, by role, or null if it starts nothing new.
def task($role):
  (. // "") as $m | ($m | sub("^\\[from [a-z]+\\]\\s*"; "")) as $t
  | if $role == $lead then
      if $t | startswith("HEARTBEAT") then {kind: "heartbeat"}
      elif $m | test("^\\[from ") then {kind: "report"}
      else {kind: "owner"} end
    else
      # crew: "BUILD F-3", "REVIEW <url>", ...; team: "GO. Cycle folder: <cycle>. ...";
      # reka, from when it had helpers (old timings): "EXPLORE. Session: <session>. ...", "VARIANT 2. Session: ..."
      ($t | capture("^(?<k>EXPLORE|VARIANT|REWORK|CRITIQUE|HANDOFF)\\b.*Session: (?<s>\\S+)")
        | {kind: (.k | ascii_downcase), subj: (.s | rtrimstr(".") | base)})
      // ($t | capture("^(?<k>BUILD|REVIEW|MERGE|RE-PLAN) (?<s>\\S+)")
        | {kind: (.k | ascii_downcase), subj: (.s | subject)})
      // ($t | capture("^(?<k>PLAN|REVISE|GO|ROUND)\\b.*Cycle folder: (?<s>\\S+)")
        | {kind: ({PLAN: "plan", REVISE: "plan", GO: "build"}[.k] // "review"), subj: (.s | base)})
      // ($t | capture("^Fix the findings in (?<s>\\S+)/review-") | {kind: "fix", subj: (.s | base)})
      // ({"STANDBY": {kind: "standby"}, "PLAN THE PROJECT": {kind: "plan", subj: "project"},
           "FINAL PASS": {kind: "final pass"}, "PASS. Ship it": {kind: "ship"}}
          | to_entries | map(select(.key as $k | $t | startswith($k)) | .value) | first)
      // (if $m | startswith("[from \($lead)]") then {kind: "other"} else null end)
    end;

windows as $w
| [inputs | select(.tool == $tool) | if .msg then .msg |= unwrap else . end] | sort_by(.ts) as $ev
| if ($ev | length) == 0 then "No \($tool) timings yet.\n" | halt_error(0) else . end
# PR url -> ticket, from any message that names a feature and then its PR:
# the builder's "<id> ready: <url>", the reviewer's "<id> FAIL (1 of 2): <url>".
| ([$ev[] | .msg // "" | capture("(?<id>\(idre)).*?(?<url>\(prre))") | {(.url): .id}] | add // {}) as $prs
# The reviewer's reports to the lead, each with the tickets it names:
# crew's feature ids and PR urls, team's cycle folder (".../<cycle>/review-<n>.md").
| [$ev[] | select(.role == $lead and ((.msg // "") | startswith("[from reviewer]")))
   | {ts, msg, subjs: (.msg | (names | map($prs[.] // .)) + [capture("(?<c>\\S+)/review-[0-9]+\\.md").c | base])}] as $reports
# Turns, then tasks, per role.
# (A report crew noted for the lead, crew verdict's and crew report's, isn't a turn.)
| [$ev | map(select(.event != "report")) | group_by(.role)[] | .[0].role as $role
   | reduce .[] as $e ({open: null, turns: []};
       (if .open then .turns += [.open + {to: $e.ts}] else . end)
       | .open = (if $e.event == "start" then {from: $e.ts, msg: $e.msg} else null end))
   | reduce .turns[] as $t ({last: null, tasks: []};
       ($t.msg | task($role)) as $new
       | if $new == null and .last != null
         then (.tasks | length - 1) as $i | .tasks[$i].to = $t.to | .tasks[$i].active += $t.to - $t.from
         else (.last.subj // "-") as $prev
           | (($new // {kind: "other"}) | .subj = ((.subj // $prev) | $prs[.] // .)) as $k
           | .tasks += [$k + {role: $role, from: $t.from, to: $t.to, active: ($t.to - $t.from)}] | .last = $k end)
   | .tasks[]]
# The second build of a ticket is a fix. A review is what the reviewer's first
# report on its ticket after it started says; without one, the second is a re-review.
| [group_by([.role, .subj])[] | sort_by(.from) | to_entries[] | .key as $i | .value as $x
   | (if $x.kind == "review" then [$reports[] | select(.ts >= $x.from and (.subjs | index($x.subj)))
       | .msg | capture("\\((?<k>re-review|full review)\\)").k] | first else null end) as $said
   | $x + if $said == "re-review" then {kind: "re-review"}
     elif $said == "full review" then (if $i == 0 then {} else {kind: "full re-review"} end)
     elif $i == 0 then {}
     else ({build: {kind: "fix"}, review: {kind: "re-review"}}[$x.kind] // {}) end]
| map(select(.kind != "standby")) | sort_by(.from) as $tasks
# Waits, one walk per ticket: the last build or fix to end, and the last review.
| ([$tasks[] | select(.subj != "-")] | group_by(.subj) | map(
     reduce sort_by(.from)[] as $x ({built: null, reviewed: null, review: [], fix: []};
       if $x | reviewing then
         (if .built and .built <= $x.from then .review += [$x.from - .built - paused(.built; $x.from; $w)] else . end) | .reviewed = $x.to | .built = null
       elif $x | building then
         (if $x.kind == "fix" and .reviewed and .reviewed <= $x.from then .fix += [$x.from - .reviewed - paused(.reviewed; $x.from; $w)] else . end)
         | .built = $x.to
       else . end))) as $waits
| ($ev[-1].ts - $ev[0].ts - paused($ev[0].ts; $ev[-1].ts; $w)) as $span
| "# \($tool) timings",
  "\($ev[0].ts | todate[:16]) to \($ev[-1].ts | todate[:16]) UTC, \($span | dur) not paused",
  "",
  "## Work",
  "| Role | Task | Runs | Median | p90 | Total |",
  "| --- | --- | ---: | ---: | ---: | ---: |",
  ($tasks | group_by([.role, .kind])[] | map(.active) as $a
    | "| \(.[0].role) | \(.[0].kind) | \($a | stats | join(" | ")) | \($a | add | dur) |"),
  "",
  "## Busy",
  "| Role | Active Share |",
  "| --- | ---: |",
  ($tasks | group_by(.role)[]
    | "| \(.[0].role) | \(map(.active) | add / ([$span, 1] | max) * 100 | floor)% |"),
  "",
  "## Waits",
  "| Wait | Description | Runs | Median | p90 |",
  "| --- | --- | ---: | ---: | ---: |",
  "| review wait | builder done to reviewer starting | \(([$waits[].review[]] | stats) | join(" | ")) |",
  "| fix wait | review done to fix starting | \(([$waits[].fix[]] | stats) | join(" | ")) |",
  "",
  "## Tickets",
  "| Ticket | Span | Builds | Reviews |",
  "| --- | ---: | ---: | ---: |",
  ([$tasks[] | select(.subj != "-" and .subj != "project")] | group_by(.subj)
   | map(select(any(.[]; building or reviewing))) | sort_by(.[0].from)[]
   | (map(.to) | max) as $end
   | "| \(.[0].subj) | \($end - .[0].from - paused(.[0].from; $end; $w) | dur) | \(map(select(building)) | length) | \(map(select(reviewing)) | length) |")
JQ
}

# lean_settings <skill>...: Claude Code settings (JSON) that keep the owner's
# own setup out of an agent's context, all but the skills named: their skills
# (~/.claude/skills), plugins, and the skills and plugins synced from claude.ai.
# Each is listed in every session's first message, about 13K tokens on a
# well-stocked machine, which a fresh context pays for again.
lean_settings() {
  local cfg="${CLAUDE_CONFIG_DIR:-$HOME/.claude}" plugins skills
  plugins="$(jq -c '.enabledPlugins // {} | map_values(false)' "$cfg/settings.json" 2>/dev/null || echo '{}')"
  skills="$(find "$cfg/skills" -mindepth 1 -maxdepth 1 ! -name '.*' 2>/dev/null | sed 's|.*/||' | jq -R . | jq -sc .)"
  jq -cn --argjson plugins "$plugins" --argjson skills "$skills" --argjson keep "$(jq -cn '$ARGS.positional' --args "$@")" '{
    enabledPlugins: $plugins, syncClaudeAiPlugins: false, syncClaudeAiSkills: false,
    skillOverrides: ($skills - $keep | map({(.): "off"}) | add // {})
  }'
}

# --- usage: tokens and API-equivalent cost, from the agents' transcripts ----
# `team usage` and `crew usage`, to compare one run with the next. Each API
# response is counted once (message id and request id), subagents included.
claude_projects() { echo "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/projects"; }
# claude_project <dir>: the Claude Code project folder of sessions run in dir.
claude_project() { echo "$(claude_projects)/$(printf %s "$1" | sed 's/[^[:alnum:]]/-/g')"; }
# transcripts_in <role> <project folder> [<session id>]: "<role><TAB><file>"
# for each of its transcripts (or that session's), subagents included.
transcripts_in() {
  local f s="${3:-*}"
  # shellcheck disable=SC2231 # $s is a glob on purpose: * or one session id
  for f in "$2"/$s.jsonl "$2"/$s/subagents/*.jsonl; do [ ! -f "$f" ] || printf '%s\t%s\n' "$1" "$f"; done
}
to_utc() { date -u -d "$1" +%Y-%m-%dT%H:%M:%S || die "not a time: $1"; } # to_utc <time>: ISO UTC
# usage_window [--since <time>] [--until <time>]: sets the caller's local
# usage_since and usage_until.
usage_window() {
  while [ $# -gt 0 ]; do
    case "$1" in
      --since) usage_since="$(to_utc "${2:?--since needs a time}")"; shift 2 ;;
      --until) usage_until="$(to_utc "${2:?--until needs a time}")"; shift 2 ;;
      *) die "unknown option $1 ($ui_name help)" ;;
    esac
  done
}
# usage_team <main checkout> [window]: team's agents work in your checkout,
# beside your own sessions, so its sessions are the ones its timing hooks
# recorded, each with its role.
usage_team() {
  local main="$1" sessions role sid d usage_since="" usage_until=""; shift
  usage_window "$@"
  sessions="$(jq -r --arg tool "$ui_name" 'select(.tool == $tool and .session) | [.role, .session] | @tsv' "$(timings_file "$main")" 2>/dev/null | sort -u)"
  [ -n "$sessions" ] || die "no team sessions recorded for $(basename "$main") yet: team records them from its next start on"
  while IFS=$'\t' read -r role sid; do
    for d in "$(claude_projects)"/*/; do [ ! -f "$d$sid.jsonl" ] || transcripts_in "$role" "${d%/}" "$sid"; done
  done <<<"$sessions" | usage_report "team on $(basename "$main")" "$usage_since" "$usage_until"
}
# usage_report <title> <since> <until> [<n> <what>]: "<role><TAB><file>" lines
# in, a Markdown report out (rendered as aligned tables on a terminal).
# since and until: ISO UTC, or empty. With n and what ("passing features"),
# it adds the cost of one.
usage_report() {
  local title="$1" since="$2" until="$3" n="${4:-0}" what="${5:-}" role f f_list
  local -A files=()
  while IFS=$'\t' read -r role f; do files[$role]+="$f"$'\n'; done
  {
    for role in "${!files[@]}"; do
      mapfile -t f_list < <(printf %s "${files[$role]}")
      grep -h '"output_tokens"' "${f_list[@]}" | jq -c --arg role "$role" --arg since "$since" --arg until "$until" '
        select((.message | type) == "object" and .message.usage and .message.model != "<synthetic>"
          and (.timestamp // "") >= $since and ($until == "" or .timestamp <= $until))
        | .message.usage as $u | ($u.cache_creation.ephemeral_1h_input_tokens // 0) as $w1
        | {$role, tr: "\(.sessionId) \(.agentId // "")", id: "\(.message.id) \(.requestId // "")",
           t: .timestamp, model: .message.model, in: ($u.input_tokens // 0), out: ($u.output_tokens // 0),
           w5: (($u.cache_creation_input_tokens // 0) - $w1), $w1, rd: ($u.cache_read_input_tokens // 0)}' 2>/dev/null || true
    done | jq -rs --arg title "$title" --argjson n "$n" --arg what "$what" -f <(jq_defs; usage_jq)
    # Checks: the Bash calls that ran tests or git hooks, their results and,
    # for a run in the background, its completion notice.
    local calls
    for role in "${!files[@]}"; do
      mapfile -t f_list < <(printf %s "${files[$role]}")
      calls="$(grep -h '"name":"Bash"' "${f_list[@]}" \
        | jq -c --arg role "$role" --arg since "$since" --arg until "$until" -f <(checks_calls_jq) 2>/dev/null)" || true
      [ -n "$calls" ] || continue
      printf '%s\n' "$calls"
      grep -h '"tool_use_id"' "${f_list[@]}" | jq -c --slurpfile ids <(jq -s 'map({(.id): true}) | add' <<<"$calls") '
        select(.type == "user") | .timestamp as $t | .toolUseResult as $r
        | .message.content[]? | select(.type == "tool_result" and $ids[0][.tool_use_id])
        | {k: "result", id: .tool_use_id, bg: ($r.backgroundTaskId? // null), $t}' 2>/dev/null || true
      grep -h '<task-id>' "${f_list[@]}" | jq -c 'select(.type == "queue-operation")
        | .timestamp as $t | .content | tostring | capture("<task-id>(?<bg>[^<]+)</task-id>") | {k: "done", bg, $t}' 2>/dev/null || true
    done | jq -rs -f <(jq_defs; checks_jq)
  } | ui_render_md
}
# checks_calls_jq: from transcript lines, each Bash call in the window that ran
# tests or git hooks, as {role, k: "call", id, what, bg, t}.
checks_calls_jq() {
  cat <<'JQ'
# The words after a command that aren't options: test files, for e2e.
def args($re): [capture("(?:\($re))(?<a>[^|>&;]*)").a | splits("\\s+") | select(. != "" and (startswith("-") | not))];
# What a command checks, or null. A chain counts once, as its first match here.
def check: "\\bpnpm (run )?e2e\\b|playwright test" as $e2e
  | if test("e2e:smoke|playwright test[^|>&;]*@smoke") then "e2e: smoke"
    elif test($e2e) then (if args($e2e) | length > 0 then "e2e: some files" else "e2e: whole suite" end)
    elif test("lefthook run") then "hooks, by hand"
    elif test("\\bgit push\\b") then "git push (pre-push hook)"
    elif test("\\bgit commit\\b") then "git commit (pre-commit hook)"
    elif test("\\bpnpm (run )?test\\b|turbo run test") then "unit tests"
    else null end;
select(.type == "assistant" and .timestamp >= $since and ($until == "" or .timestamp <= $until)) | .timestamp as $t
| .message.content[]? | select(.type == "tool_use" and .name == "Bash")
| ((.input.command // "") | check) as $what | select($what)
| {$role, k: "call", id, $what, bg: (.input.run_in_background == true), t: $t}
JQ
}
# checks_jq: the usage report's Checks section, from the calls, results and
# completion notices usage_report pulls out.
checks_jq() {
  cat <<'JQ'
(map(select(.k == "result")) | INDEX(.id)) as $res
| (map(select(.k == "done")) | group_by(.bg) | map({key: .[0].bg, value: (map(.t) | min)}) | from_entries) as $done
| [.[] | select(.k == "call") | $res[.id] as $r
   | (if .bg then $done[$r.bg // ""] else $r.t end) as $end
   | {role, what, s: (if $end then ($end | time) - (.t | time) else null end)}] as $runs
| if ($runs | length) == 0 then empty else
  "", "## Checks", "",
  "The Bash calls that ran tests or git hooks, from the call to its result (for a run in the background, to its completion notice).", "",
  "| Role | Check | Runs | Median | p90 | Total |", "| --- | --- | ---: | ---: | ---: | ---: |",
  ($runs | group_by([.role, .what])[] | map(.s | values) as $s
    | "| \(.[0].role) | \(.[0].what) | \(length) | \($s | stats[1:] | join(" | ")) | \($s | add | dur) |")
  end
JQ
}
# Shared by the timings and usage reports.
jq_defs() {
  cat <<'JQ'
def pad2: tostring | if length < 2 then "0" + . else . end;
def pct($p): sort | .[(length * $p | ceil) - 1];
def time: sub("\\.[0-9]+Z$"; "Z") | fromdateiso8601;
# A message without hc's closing tag (the hook strips the opening one; older timings kept the closing one).
def unwrap: sub("\\s*</hc>.*$"; "");
def dur: if . == null then "-" else (floor) as $s
  | if $s >= 3600 then "\($s / 3600 | floor)h\($s % 3600 / 60 | floor | pad2)m"
    elif $s >= 60 then "\($s / 60 | floor)m" else "\($s)s" end end;
# A list's count, median and slowest 10%.
def stats: [length, (pct(0.5) | dur), (pct(0.9) | dur)];
JQ
}
usage_jq() {
  cat <<'JQ'
# Per million tokens: input, output, cache read, cache write 5 min / 1 h
# (Claude API reference, Nov 2026). A model not listed is counted, not priced.
def prices: {"claude-opus-5-5": [4, 20, 0.2, 5, 8], "claude-sonnet-5-5": [2, 10, 0.1, 2.5, 4],
  "claude-haiku-5-5": [0.1, 0.5, 0.01, 0.125, 0.2], "claude-fable-5-2": [8, 40, 0.2, 10, 16]};
def parts: prices[.model] as $p | if $p then
  {in: (.in * $p[0]), out: (.out * $p[1]), rd: (.rd * $p[2]), w: (.w5 * $p[3] + .w1 * $p[4])} | map_values(. / 1e6)
  else {in: 0, out: 0, rd: 0, w: 0} end;
def cost: parts | add;
def tok: if . >= 1e9 then "\(. / 1e7 | round / 100)B" elif . >= 1e6 then "\(. / 1e5 | round / 10)M"
  elif . >= 1e3 then "\(. / 1e3 | round)K" else tostring end;
def usd: (. * 100 | round) as $c | "$\($c / 100 | floor).\($c % 100 | pad2)";
def share($t): if $t > 0 then . / $t * 100 | round else 0 end;
def short: sub("^claude-"; "") | sub("-(?<v>[0-9]+)-(?<w>[0-9]+)$"; " \(.v).\(.w)");
# A row's cells from Transcripts to Cache reads, for a role's calls or all of them.
def cells: "\(map(.tr) | unique | length) | \(length) | \(map(.out) | add | tok) | \(map(.w5 + .w1) | add | tok) | \(map(.rd) | add | tok)";

group_by(.id) | map(max_by(.out)) as $calls
| if ($calls | length) == 0 then "No model calls found for \($title)." else
  ($calls | map(parts) | {rd: (map(.rd) | add), w: (map(.w) | add), out: (map(.out) | add), in: (map(.in) | add)}) as $k
  | ($k | add) as $total
  | ($calls | map(.t | time)) as $ts
  | "# Usage: \($title)", "",
    "\($ts | min | strftime("%Y-%m-%d %H:%M")) to \($ts | max | strftime("%Y-%m-%d %H:%M")) UTC, \((($ts | max) - ($ts | min)) / 360 | round / 10) h. Cost is API-equivalent, at Claude API prices; on the Claude plan it isn't a bill.", "",
    "| Role | Models | Transcripts | Calls | Output | Cache writes | Cache reads | Context per call: median / p90 / max | Cost |",
    "| --- | --- | ---: | ---: | ---: | ---: | ---: | --- | ---: |",
    ($calls | group_by(.role) | sort_by(-(map(cost) | add))[]
      | map(.in + .w5 + .w1 + .rd) as $c
      | "| \(.[0].role) | \(group_by(.model) | sort_by(-length) | map("\(.[0].model | short)\(if length < 20 then " (\(length) calls)" else "" end)") | join(", ")) | \(cells) | \($c | pct(0.5) | tok) / \($c | pct(0.9) | tok) / \($c | max | tok) | \(map(cost) | add | usd) |"),
    "| **Total** | | \($calls | cells) | | **\($total | usd)** |",
    "",
    "Cost by kind of token: cache reads \($k.rd | usd) (\($k.rd | share($total))%), cache writes \($k.w | usd) (\($k.w | share($total))%), output \($k.out | usd) (\($k.out | share($total))%), new input \($k.in | usd). Cache writes kept 5 minutes: \($calls | map(.w5) | add | tok) tokens; kept 1 hour, at 1.6 times the price: \($calls | map(.w1) | add | tok).",
    (if $n > 0 then "", "\($n) \($what): about \($total / $n | usd) each." else empty end),
    ($calls | map(select(prices[.model] == null) | .model) | unique
      | if length > 0 then "", "Not priced (no price on record): \(join(", ")). Their tokens are in the table." else empty end),
    "", "Context per call: new input, cache writes and cache reads. Transcripts: each session and subagent."
  end
JQ
}
