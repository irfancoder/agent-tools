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
  # Only the letters of "crew" and "team".
  local -A top=([c]='▄▀▀' [r]='█▀▄' [e]='██▀' [w]='█   █' [t]='▀█▀' [a]='▄▀▄' [m]='█▄ ▄█')
  local -A bot=([c]='▀▄▄' [r]='█▀▄' [e]='█▄▄' [w]='▀▄▀▄▀' [t]=' █ ' [a]='█▀█' [m]='█ ▀ █')
  local colours=() i l sgr line1="" line2=""
  read -ra colours <<<"$ui_accent"
  for ((i = 0; i < ${#ui_name}; i++)); do
    l="${ui_name:i:1}" sgr="1;38;5;${colours[i % ${#colours[@]}]}"
    line1+="$(ui_c "$sgr" "${top[$l]}") "
    line2+="$(ui_c "$sgr" "${bot[$l]}") "
  done
  printf '\n  %s\n  %s  %s\n\n' "$line1" "$line2" "$(ui_dim "$1")"
}

# The four roles, each with its own mark and colour.
ui_role() { # ui_role <role> [width]: its mark and name, coloured, padded to width
  local sgr text
  case "$1" in
    lead) sgr='1;35' text="◆ $1" ;;
    planner) sgr='1;34' text="● $1" ;;
    builder) sgr='1;32' text="▲ $1" ;;
    reviewer) sgr='1;33' text="■ $1" ;;
    *) sgr=0 text="$1" ;;
  esac
  ui_c "$sgr" "$(printf "%-${2:-0}s" "$text")"
}
ui_roles() { printf '  %s  %s  %s  %s\n' "$(ui_role lead)" "$(ui_role planner)" "$(ui_role builder)" "$(ui_role reviewer)"; }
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
# ui_help <tagline> <<'EOF' ... EOF: the banner, then a help text in which
# "  cmd args  description" lines (two spaces end the command) get the command
# in bold, "# Heading" lines become headings, and deeper-indented lines are dim.
ui_help() {
  ui_banner "$1"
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

# --- shared checks --------------------------------------------------------
default_branch() { # default_branch <repo>: origin's default branch, main if unknown
  local d; d="$(git -C "$1" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)"
  echo "${d#origin/}"
}
main_checkout() { git -C "$1" worktree list --porcelain | sed -n '1s/^worktree //p'; } # names the repo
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
declare -A models=([lead]=opus [planner]=opus [builder]=sonnet [reviewer]=opus)
models_set() { # models_set <role>=<model>...
  local kv
  for kv in "$@"; do
    [[ "$kv" == *=?* ]] && [ -n "${models[${kv%%=*}]+x}" ] \
      || die "a model is <role>=<model>, the role being lead, planner, builder or reviewer (got: $kv)"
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
models_save() { local r; for r in lead planner builder reviewer; do echo "$r ${models[$r]}"; done > "$1"; }
models_line() { printf 'lead %s, planner %s, builder %s, reviewer %s' "${models[lead]}" "${models[planner]}" "${models[builder]}" "${models[reviewer]}"; }
models_from() { # models_from [file]: its "<role> <model>" lines, if it exists (default: this machine's)
  local f="${1:-${XDG_CONFIG_HOME:-$HOME/.config}/agent-tools/models}" r m
  [ -f "$f" ] || return 0
  while read -r r m _; do
    case "$r" in ""|"#"*) continue ;; esac
    models_set "$r=$m"
  done < "$f"
}
