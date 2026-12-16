#!/usr/bin/env bash
# build.sh: assembles the agent tools into <out>, the one build that Nix
# (default.nix) and Homebrew (irfancoder/homebrew-tools) both run. Each tool is its
# script with lib.sh in front of it, in <out>/bin, and its data in
# <out>/share/agent-tools:
#   herdr-wt   (no data)
#   team       roles/          the prompt slices; team composes each with the preamble
#   crew       crew-roles/     the prompt slices; crew composes each with the preamble and the crew's facts
#              crew-settings/  each role's Claude Code settings (crew/settings.sh)
#   reka       reka-roles/     ux's prompt
#              design-format.md  the .design/ format its agents write
#              REKA_IMPECCABLE  the tested impeccable version, from reka/IMPECCABLE_VERSION
# team, crew and reka call herdr-wt, so it must be on --path or built alongside.
#
# build.sh <out> <tool>... [--bash <path>] [--path <dirs>] [--prefix <dir>]
#   --bash   the interpreter for the shebang (default: /usr/bin/env bash). It
#            must be bash 4 or newer, which macOS's own /bin/bash isn't.
#   --path   colon-separated dirs to put first on PATH: the GNU tools, jq, gh,
#            git and node the scripts expect. The tools' own bin comes first.
#   --prefix where <out> is at run time, if not there (Homebrew's opt path,
#            so agents already running keep working through an upgrade).
# Needs jq at build time for crew.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
usage="usage: build.sh <out> <herdr-wt|team|crew|reka>... [--bash <path>] [--path <dirs>] [--prefix <dir>]"
out="${1:?$usage}"; shift
interp="/usr/bin/env bash" path="" prefix="" tools=()
while [ $# -gt 0 ]; do
  case "$1" in
    --bash) interp="${2:?}"; shift 2 ;;
    --path) path="${2:?}"; shift 2 ;;
    --prefix) prefix="${2:?}"; shift 2 ;;
    herdr-wt|team|crew|reka) tools+=("$1"); shift ;;
    *) echo "build.sh: unknown argument: $1" >&2; echo "$usage" >&2; exit 1 ;;
  esac
done
[ ${#tools[@]} -gt 0 ] || { echo "$usage" >&2; exit 1; }
mkdir -p "$out/bin"
out="$(cd "$out" && pwd)"
data="$out/share/agent-tools"
mkdir -p "$data"
prefix="${prefix:-$out}"
share="$prefix/share/agent-tools"
version="AGENT_TOOLS_VERSION=$(<"$here/VERSION")" # what `team version` and `crew version` print

# tool <name> <script> [VAR=value...]: the script, behind the same header
# Nix's writeShellApplication writes: strict mode, its variables, its PATH.
tool() {
  local name="$1" src="$2" kv; shift 2
  {
    printf '#!%s\nset -o errexit\nset -o nounset\nset -o pipefail\n' "$interp"
    for kv in "$@"; do printf 'export %s=%q\n' "${kv%%=*}" "${kv#*=}"; done
    # The PATH it was run with, for the agents it starts (`<tool> claude`):
    # theirs, not this script's tools first.
    printf '\nexport AGENT_TOOLS_CALLER_PATH="${AGENT_TOOLS_CALLER_PATH:-$PATH}"\nexport PATH=%q:"$PATH"\n\n' "$prefix/bin${path:+:$path}"
    cat "$here/lib.sh"; [ -z "$(tail -c1 "$here/lib.sh")" ] || echo; cat "$src"
  } > "$out/bin/$name"
  chmod 755 "$out/bin/$name"
}

for t in "${tools[@]}"; do
  case "$t" in
    herdr-wt) tool herdr-wt "$here/herdr-wt" ;;
    team)
      mkdir -p "$data/roles" && cp -R "$here/roles/." "$data/roles/"
      tool team "$here/team" "$version" "AGENT_TEAM_ROLES=$share/roles"
      ;;
    crew)
      mkdir -p "$data/crew-roles" "$data/crew-settings" && cp -R "$here/crew/roles/." "$data/crew-roles/"
      for r in lead builder reviewer; do
        bash "$here/crew/settings.sh" "$r" > "$data/crew-settings/$r.json"
      done
      tool crew "$here/crew/crew" "$version" "CREW_ROLES=$share/crew-roles" "CREW_SETTINGS=$share/crew-settings"
      ;;
    reka)
      mkdir -p "$data/reka-roles" && cp -R "$here/reka/roles/." "$data/reka-roles/"
      cp "$here/docs/design-format.md" "$data/design-format.md"
      tool reka "$here/reka/reka" "$version" "REKA_ROLES=$share/reka-roles" "REKA_FORMAT=$share/design-format.md" \
        "REKA_IMPECCABLE=$(<"$here/reka/IMPECCABLE_VERSION")"
      ;;
  esac
done
