#!/usr/bin/env bash
# render.sh: redraws the README's terminal images (docs/img/*.svg) from the
# tools' real output. Builds them into a temp folder, runs each command on a
# pseudo-terminal so it prints in colour, and draws that with ansi2svg.py.
# Needs bash 4+ and python3. Run it from anywhere: bash docs/img/render.sh
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)" root="$(cd "$here/../.." && pwd)"
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
bash "$root/build.sh" "$out/build" herdr-wt team crew reka >/dev/null
# An empty config folder, so the help shows the default models, not this machine's.
export PATH="$out/build/bin:$PATH" XDG_CONFIG_HOME="$out/config" TERM=xterm-256color
unset NO_COLOR

# pty <command...>: run it on a pseudo-terminal (util-linux script, or BSD's on macOS).
if script --version >/dev/null 2>&1; then pty() { script -qec "$*" /dev/null; }
else pty() { script -q /dev/null "$@"; }; fi

# shoot <name> <command...>: <name>.svg, titled with the command.
shoot() {
  local name="$1"; shift
  pty "$@" | python3 "$here/ansi2svg.py" "$ $*" > "$here/$name.svg"
  echo "docs/img/$name.svg"
}
shoot team-help team help
shoot crew-help crew help
shoot reka-help reka help
